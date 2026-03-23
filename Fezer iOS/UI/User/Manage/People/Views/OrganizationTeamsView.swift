import SwiftUI

struct OrganizationTeamsView: View {
	@ObservedObject var viewModel: OrganizationViewModel
	@Binding var searchText: String
	@Environment(\.colorScheme) private var colorScheme
	@State private var collapsedSectionKeys: Set<String> = []

	var body: some View {
		Group {
			if viewModel.isLoadingTeams && viewModel.teams.isEmpty {
				loadingState
			} else if viewModel.teams.isEmpty {
				emptyState
			} else {
				teamsList
			}
		}
		.task {
			await viewModel.loadCompanies()
			await viewModel.loadTeams()
		}
		.onReceive(NotificationCenter.default.publisher(for: NotificationNames.teamDidUpdate)) { notification in
			searchText = ""
			collapsedSectionKeys = []
			if let idStr = notification.userInfo?["teamId"] as? String,
			   let teamId = UUID(uuidString: idStr),
			   let updated = TeamManager.shared.getTeam(by: teamId) {
				viewModel.updateTeamInPlace(updated)
			} else {
				Task { await viewModel.loadTeams() }
			}
		}
		.refreshable {
			await viewModel.loadCompanies()
			await viewModel.loadTeams()
		}
	}

	private var loadingState: some View {
		VStack(spacing: 0) {
			ProgressView()
				.progressViewStyle(.linear)
				.tint(.indigo)
			Spacer()
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var emptyState: some View {
		OrgEmptyState(
			icon: "person.3",
			title: "No Teams Yet",
			message: "Tap + to create a team",
			action: nil,
			actionLabel: nil
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var teamsList: some View {
		let groups = viewModel.organizeTeamsByCompany(filteredTeams)
		return List {
			ForEach(groups) { group in
				Section {
					CollapsibleSectionHeader(
						title: group.displayName,
						count: group.teams.count,
						systemImage: group.icon,
						tint: group.companyId == nil ? .indigo : .blue,
						isCollapsed: collapsedSectionKeys.contains(sectionKey(for: group)),
						onToggle: { toggleSection(sectionKey(for: group)) },
						onDelete: nil
					)

					if !collapsedSectionKeys.contains(sectionKey(for: group)) {
						ForEach(group.teams) { team in
							teamRow(team)
								.listRowInsets(EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 16))
						}
					}
				}
			}
		}
		.listStyle(.insetGrouped)
		.contentMargins(.bottom, 80)
		.scrollDismissesKeyboard(.immediately)
	}

	private func sectionKey(for group: TeamGroup) -> String {
		"company::\(group.id)"
	}

	private func toggleSection(_ key: String) {
		withAnimation(.snappy) {
			if collapsedSectionKeys.contains(key) { collapsedSectionKeys.remove(key) }
			else { collapsedSectionKeys.insert(key) }
		}
	}

	private var filteredTeams: [Team] {
		let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !q.isEmpty else { return viewModel.teams }
		return viewModel.teams.filter {
			$0.name.lowercased().contains(q) ||
			($0.companyName?.lowercased().contains(q) ?? false)
		}
	}

	private func teamRow(_ team: Team) -> some View {
		NavigationLink {
			TeamDetailView(team: team)
		} label: {
			HStack(spacing: 14) {
				teamAvatarView(team)

				VStack(alignment: .leading, spacing: 4) {
					Text(team.name)
						.font(.body.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)

					HStack(spacing: 6) {
						OrgStatLabel(icon: "person.2", text: "\(team.memberCount) members")
						if let companyName = team.companyName {
							Text("·")
								.foregroundStyle(.quaternary)
							Text(companyName)
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
				}

				Spacer(minLength: 8)
			}
			.padding(.vertical, 8)
		}
		.listRowBackground(
			Color(UIColor.secondarySystemGroupedBackground)
				.overlay(colorScheme == .dark ? Color.black.opacity(0.18) : Color.white.opacity(0.22))
		)
		.swipeActions(edge: .trailing, allowsFullSwipe: false) {
			Button(role: .destructive) {
				Task { await deleteTeam(team) }
			} label: { Label("Delete", systemImage: "trash") }
		}
		.contextMenu {
			Button(role: .destructive) {
				Task { await deleteTeam(team) }
			} label: { Label("Delete", systemImage: "trash") }
		}
	}

	@ViewBuilder
	private func teamAvatarView(_ team: Team) -> some View {
		if let companyId = team.companyId,
		   let company = viewModel.companies.first(where: { $0.id == companyId }) {
			CompanyAvatarView(company: company, size: 44)
		} else {
			OrgEntityIcon(systemName: "person.3", tint: .indigo, size: 44)
		}
	}

	private func deleteTeam(_ team: Team) async {
		let ok = await TeamManager.shared.deleteTeam(id: team.id)
		if ok {
			await viewModel.loadTeams()
		} else {
			viewModel.errorMessage = TeamManager.shared.errorMessage
		}
	}
}
