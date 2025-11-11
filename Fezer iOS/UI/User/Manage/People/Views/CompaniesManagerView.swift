import SwiftUI

struct CompaniesManagerView: View {
	let currentUser: User
	@ObservedObject var viewModel: PeopleDashboardViewModel

	@State private var selectedCompany: Company?
	@State private var selectedTeam: Team?
	@State private var companyToDelete: Company?
	@State private var showDeleteAlert = false

	init(currentUser: User, viewModel: PeopleDashboardViewModel) {
		self.currentUser = currentUser
		self._viewModel = ObservedObject(wrappedValue: viewModel)
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 20) {
			if viewModel.companyNodes.isEmpty && viewModel.isLoading {
				loadingState
			} else if viewModel.companyNodes.isEmpty {
				emptyState
			} else {
				companyHierarchy
			}

			if !viewModel.orphanTeams.isEmpty {
				orphanTeamsSection
			}
		}
		.animation(.easeInOut(duration: 0.2), value: viewModel.companyNodes.count)
		.navigationDestination(item: $selectedCompany) { company in
			CompanyDetailView(company: company)
		}
		.navigationDestination(item: $selectedTeam) { team in
			TeamDetailView(team: team)
		}
		.alert("Delete Company", isPresented: $showDeleteAlert, presenting: companyToDelete) { company in
			Button("Delete", role: .destructive) {
				Task { await delete(company) }
			}
			Button("Cancel", role: .cancel) { }
		} message: { company in
			Text("Are you sure you want to delete \(company.name)? This action cannot be undone.")
		}
	}

	private var loadingState: some View {
		HStack {
			ProgressView()
			Text("Loading companies…")
				.font(.footnote)
				.foregroundColor(.secondary)
		}
		.frame(maxWidth: .infinity, minHeight: 200)
	}

	private var emptyState: some View {
		VStack(spacing: 16) {
			Image(systemName: "building.2.crop.circle")
				.font(.system(size: 54))
				.foregroundColor(.secondary)

			Text("No companies yet")
				.font(.headline)

			Text("Create a company to group teams and manage reporting lines.")
				.font(.subheadline)
				.foregroundColor(.secondary)
				.multilineTextAlignment(.center)
				.padding(.horizontal, 32)
		}
		.frame(maxWidth: .infinity, minHeight: 220)
		.padding(.top, 24)
	}

	private var companyHierarchy: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
			ForEach(viewModel.companyNodes) { node in
				companyCard(for: node)
			}
		}
	}

	private func companyCard(for node: PeopleDashboardViewModel.CompanyNode) -> some View {
        VStack(alignment: .leading, spacing: 14) {
			HStack(alignment: .top) {
				VStack(alignment: .leading, spacing: 6) {
					Text(node.company.name)
						.font(.headline)
                    HStack(spacing: 12) {
                        Label("\(node.memberCount) positions", systemImage: "person.3")
							.font(.caption)
							.foregroundColor(.secondary)
						Label("\(node.activeTeamCount) teams", systemImage: "rectangle.3.group")
							.font(.caption)
							.foregroundColor(.secondary)
					}
				}
				Spacer()
				Menu {
					Button {
						selectedCompany = node.company
					} label: {
						Label("Manage Members", systemImage: "person.crop.circle.badge.checkmark")
					}

					if node.memberCount == 0 && node.teams.isEmpty {
						Button(role: .destructive) {
							companyToDelete = node.company
							showDeleteAlert = true
						} label: {
							Label("Delete Company", systemImage: "trash")
						}
					}
				} label: {
					Image(systemName: "ellipsis.circle")
						.font(.title3)
						.foregroundColor(.secondary)
				}
			}

            if let firstTeam = node.teams.first {
                let extra = max(node.teams.count - 1, 0)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Primary team")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack {
                        Text(firstTeam.name)
                            .font(.body.weight(.medium))
                        if extra > 0 {
                            Text("+\(extra) more")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                }
            } else {
                Text("No teams assigned")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    selectedCompany = node.company
                } label: {
                    Label("Positions", systemImage: "briefcase.fill")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Button {
                    selectedCompany = node.company
                } label: {
                    Label("Details", systemImage: "arrow.up.right")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
		}
		.cardStyle()
	}

	private var orphanTeamsSection: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack {
				Label("Unassigned Teams", systemImage: "exclamationmark.triangle")
					.font(.headline)
					.foregroundColor(.orange)
				Spacer()
			}

			Text("These teams do not yet belong to a company.")
				.font(.subheadline)
				.foregroundColor(.secondary)

			ForEach(viewModel.orphanTeams) { team in
				Button {
					selectedTeam = team
				} label: {
					HStack {
						VStack(alignment: .leading, spacing: 4) {
							Text(team.name)
								.font(.body.weight(.medium))
							Text("\(team.memberCount) members")
								.font(.caption)
								.foregroundColor(.secondary)
						}
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundColor(Color(UIColor.tertiaryLabel))
					}
					.padding(.vertical, 8)
				}
				.buttonStyle(.plain)
				.dividerIfNeeded(next: team.id != viewModel.orphanTeams.last?.id)
			}
		}
		.cardStyle()
	}

	private func delete(_ company: Company) async {
		do {
			try await CompanySupabaseService.shared.deleteCompany(id: company.id)
			await viewModel.refresh()
		} catch {
			print("Failed to delete company: \(error.localizedDescription)")
		}
	}
}

private extension View {
	func dividerIfNeeded(next condition: Bool) -> some View {
		self
			.overlay(
				Divider()
					.padding(.leading, 0)
					.opacity(condition ? 1 : 0),
				alignment: .bottom
			)
	}

	func cardStyle() -> some View {
		self
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color(.systemBackground))
			.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
			.shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 6)
	}
}
