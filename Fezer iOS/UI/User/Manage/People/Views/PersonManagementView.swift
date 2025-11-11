import SwiftUI

struct PersonManagementView: View {
	let currentUser: User
	let user: User
	@ObservedObject var viewModel: PeopleDashboardViewModel

	@State private var showingAssignSheet = false
	@State private var showingMembershipSheet = false
	@State private var showingCompanySheet = false
	@State private var showingPermissionsSheet = false
	@State private var showProfile = false

	init(
		currentUser: User,
		user: User,
		viewModel: PeopleDashboardViewModel
	) {
		self.currentUser = currentUser
		self.user = user
		self._viewModel = ObservedObject(wrappedValue: viewModel)
	}

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				headerCard
				shiftCard
				assignmentsCard
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 20)
		}
		.background(Color(.systemGroupedBackground).ignoresSafeArea())
		.navigationTitle("Manage")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button {
					showPermissionsSheet()
				} label: {
					Image(systemName: "lock.shield")
				}
			}
		}
		.sheet(isPresented: $showingAssignSheet, onDismiss: refreshData) {
			AssignToTeamSheet(user: user) {
				refreshData()
			}
		}
		.sheet(isPresented: $showingMembershipSheet, onDismiss: refreshData) {
			ManageMembershipsSheet(user: user)
		}
		.sheet(isPresented: $showingCompanySheet, onDismiss: refreshData) {
			SetCompanySheet(user: user) {
				refreshData()
			}
		}
		.sheet(isPresented: $showingPermissionsSheet, onDismiss: refreshData) {
			PermissionsSheet(user: user, viewModel: viewModel)
		}
		.navigationDestination(isPresented: $showProfile) {
			ProfileView(user: user)
		}
	}

	private var status: PeopleDashboardViewModel.PersonStatus? {
		viewModel.status(for: user.id)
	}

	private var teams: [Team] {
		viewModel.teams(for: user.id)
	}

	private var squads: [Squad] {
		viewModel.squadMemberships(for: user.id)
	}

	private var company: Company? {
		viewModel.company(for: user)
	}

	private var headerCard: some View {
		VStack(alignment: .leading, spacing: 14) {
			PeoplePersonCard(
				user: user,
				status: status,
				teams: teams,
				company: company,
				onAvatarTap: { showProfile = true },
				onCardTap: { }
			)
			.allowsHitTesting(false)

			HStack(spacing: 12) {
				PersonActionButton(icon: "person.crop.circle.badge.plus", label: "Assign") {
					showingAssignSheet = true
				}
				PersonActionButton(icon: "person.3", label: "Teams") {
					showingMembershipSheet = true
				}
				PersonActionButton(icon: "building.2.fill", label: "Company") {
					showingCompanySheet = true
				}
				PersonActionButton(icon: "lock.shield", label: "Permissions") {
					showPermissionsSheet()
				}
			}
		}
		.cardStyle()
	}

	private var shiftCard: some View {
		VStack(alignment: .leading, spacing: 10) {
			Label("Shift", systemImage: "clock.badge.checkmark")
				.font(.subheadline.weight(.semibold))

			if let status = status {
				Text(status.summary)
					.font(.body)
					.foregroundColor(status.isClockedIn ? .green : .secondary)

				if status.isClockedIn {
					if let projectId = status.projectId, let project = viewModel.project(for: projectId) {
						Label(project.displayName, systemImage: "hammer")
							.font(.caption)
							.foregroundColor(.secondary)
					} else if let projectName = status.projectName {
						Label(projectName, systemImage: "hammer")
							.font(.caption)
							.foregroundColor(.secondary)
					}

					if let clockIn = status.clockInTime {
						let relative = RelativeDateTimeFormatter().localizedString(for: clockIn, relativeTo: Date())
						Text("Clocked in \(relative)")
							.font(.caption)
							.foregroundColor(.secondary)
					}

					if let notes = status.notes, !notes.isEmpty {
						Text(notes)
							.font(.caption)
							.foregroundColor(.secondary)
							.padding(.top, 2)
					}
				}
			} else {
				Text("Not on shift right now")
					.font(.body)
					.foregroundColor(.secondary)
			}
		}
		.cardStyle()
	}

	private var assignmentsCard: some View {
		VStack(alignment: .leading, spacing: 12) {
			Label("Assignments", systemImage: "person.3.sequence")
				.font(.subheadline.weight(.semibold))

			AssignmentRow(title: "Company", value: company?.name ?? "None", icon: "building.2")

			AssignmentRow(
				title: "Teams",
				value: teams.isEmpty ? "None" : teams.map { $0.name }.joined(separator: ", "),
				icon: "person.3.fill"
			)

			if !squads.isEmpty {
				AssignmentRow(
					title: "Squads",
					value: squads.map { $0.name }.joined(separator: ", "),
					icon: "person.2.wave.2"
				)
			}
		}
		.cardStyle()
	}

	private struct PersonActionButton: View {
		let icon: String
		let label: String
		let action: () -> Void

		var body: some View {
			Button(action: action) {
				HStack(spacing: 6) {
					Image(systemName: icon)
						.font(.caption.weight(.semibold))
					Text(label)
						.font(.caption.weight(.semibold))
				}
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity)
				.background(Color(.tertiarySystemBackground))
				.foregroundColor(.primary)
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			}
		}
	}

	private struct AssignmentRow: View {
		let title: String
		let value: String
		let icon: String

		var body: some View {
			HStack(alignment: .top, spacing: 10) {
				Image(systemName: icon)
					.foregroundColor(.secondary)
					.font(.caption.weight(.semibold))
				VStack(alignment: .leading, spacing: 2) {
					Text(title.uppercased())
						.font(.caption)
						.foregroundColor(.secondary)
					Text(value)
						.font(.body)
				}
				Spacer()
			}
		}
	}

	private func refreshData() {
		Task {
			await viewModel.refresh()
		}
	}

	private func showPermissionsSheet() {
		showingPermissionsSheet = true
	}
}

private extension View {
	func cardStyle() -> some View {
		self
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color(.systemBackground))
			.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
			.shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 6)
	}
}

