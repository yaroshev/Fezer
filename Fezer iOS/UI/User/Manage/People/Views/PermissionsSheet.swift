import SwiftUI

struct PermissionsSheet: View {
	let user: User
	@ObservedObject var viewModel: PeopleDashboardViewModel

	@Environment(\.dismiss) private var dismiss

	@State private var role: User.UserRole
	@State private var teamRoles: [UUID: TeamRole] = [:]
	@State private var squadRoles: [UUID: SquadRole] = [:]
	@State private var teamMemberships: [TeamMember] = []
	@State private var squadMemberships: [SquadMember] = []
	@State private var isLoading = true
	@State private var isSaving = false
	@State private var errorMessage: String?

	private let teamManager = TeamManager.shared

	init(user: User, viewModel: PeopleDashboardViewModel) {
		self.user = user
		self.viewModel = viewModel
		_role = State(initialValue: user.role)
	}

	var body: some View {
		NavigationView {
			Form {
				accountSection
				teamRolesSection
				squadRolesSection

				if let errorMessage {
					Section {
						Text(errorMessage)
							.foregroundColor(.red)
					}
				}
			}
			.navigationTitle("Permissions")
			.toolbar {
				ToolbarItem(placement: .navigationBarLeading) {
					Button("Cancel") { dismiss() }
				}
				ToolbarItem(placement: .navigationBarTrailing) {
					Button {
						Task { await save() }
					} label: {
						if isSaving {
							ProgressView()
						} else {
							Text("Save")
								.fontWeight(.semibold)
						}
					}
					.disabled(isSaving || isLoading)
				}
			}
			.task { await loadAssignments() }
		}
	}

	private var accountSection: some View {
		Section {
			Picker("App Role", selection: $role) {
				ForEach(User.UserRole.allCases, id: \.self) { role in
					Text(role.displayName).tag(role)
				}
			}
		} footer: {
			Text("App role determines global access levels across Fezer.")
		}
	}

	@ViewBuilder
	private var teamRolesSection: some View {
		if isLoading {
			Section {
				HStack {
					ProgressView()
					Text("Loading teams…")
						.foregroundColor(.secondary)
				}
			}
		} else if teamMemberships.isEmpty {
			Section(header: Text("Team Roles")) {
				Text("Not assigned to any teams.")
					.foregroundColor(.secondary)
			}
		} else {
			Section(header: Text("Team Roles"), footer: Text("Team leaders can assign members, manage squads, and approve work.")) {
				ForEach(teamMemberships, id: \.id) { membership in
					Picker(teamName(for: membership.teamId), selection: Binding(get: {
						teamRoles[membership.teamId] ?? membership.role
					}, set: { newValue in
						teamRoles[membership.teamId] = newValue
					})) {
						ForEach(TeamRole.allCases, id: \.self) { role in
							Text(role.displayName).tag(role)
						}
					}
				}
			}
		}
	}

	@ViewBuilder
	private var squadRolesSection: some View {
		if isLoading {
			EmptyView()
		} else if squadMemberships.isEmpty {
			Section(header: Text("Squad Roles")) {
				Text("Not assigned to any squads.")
					.foregroundColor(.secondary)
			}
		} else {
			Section(header: Text("Squad Roles"), footer: Text("Squad leads coordinate day-to-day tasks within their squads.")) {
				ForEach(squadMemberships, id: \.id) { membership in
					Picker(squadName(for: membership.squadId), selection: Binding(get: {
						squadRoles[membership.squadId] ?? membership.role
					}, set: { newValue in
						squadRoles[membership.squadId] = newValue
					})) {
						ForEach(SquadRole.allCases, id: \.self) { role in
							Text(role.displayName).tag(role)
						}
					}
				}
			}
		}
	}

	@MainActor
	private func loadAssignments() async {
		isLoading = true
		errorMessage = nil

		let memberships = await teamManager.fetchTeamMemberships(for: user.id)
		var teamRoleMap: [UUID: TeamRole] = [:]
		memberships.forEach { teamRoleMap[$0.teamId] = $0.role }

		var squadList: [SquadMember] = []
		var squadRoleMap: [UUID: SquadRole] = [:]

		for membership in memberships {
			await teamManager.loadSquads(for: membership.teamId)
			let squads = teamManager.getSquads(for: membership.teamId)

			for squad in squads {
				await teamManager.loadSquadMembers(for: squad.id)
				let members = teamManager.getSquadMembers(for: squad.id)
				if let record = members.first(where: { $0.userId == user.id }) {
					squadList.append(record)
					squadRoleMap[record.squadId] = record.role
				}
			}
		}

		self.teamMemberships = memberships
		self.teamRoles = teamRoleMap
		self.squadMemberships = squadList
		self.squadRoles = squadRoleMap
		self.isLoading = false
	}

	@MainActor
	private func save() async {
		isSaving = true
		errorMessage = nil

		do {
			try await UserManagementService.shared.updateUserRole(userId: user.id, role: role)

			for membership in teamMemberships {
				let desiredRole = teamRoles[membership.teamId] ?? membership.role
				if desiredRole != membership.role {
					let success = await teamManager.updateTeamMemberRole(teamId: membership.teamId, userId: user.id, role: desiredRole)
					if !success {
						throw PermissionsError.teamUpdateFailed(teamName(for: membership.teamId))
					}
				}
			}

			for membership in squadMemberships {
				let desiredRole = squadRoles[membership.squadId] ?? membership.role
				if desiredRole != membership.role {
					let success = await teamManager.updateSquadMemberRole(squadId: membership.squadId, userId: user.id, role: desiredRole)
					if !success {
						throw PermissionsError.squadUpdateFailed(squadName(for: membership.squadId))
					}
				}
			}

			await viewModel.refresh()

			isSaving = false
			dismiss()
		} catch {
			isSaving = false
			if let permissionsError = error as? PermissionsError {
				errorMessage = permissionsError.localizedDescription
			} else {
				errorMessage = error.localizedDescription
			}
		}
	}

	private func teamName(for teamId: UUID) -> String {
		viewModel.teams.first(where: { $0.id == teamId })?.name ?? "Team"
	}

	private func squadName(for squadId: UUID) -> String {
		for (_, squads) in teamManager.squads {
			if let squad = squads.first(where: { $0.id == squadId }) {
				return squad.name
			}
		}
		return "Squad"
	}

	private enum PermissionsError: LocalizedError {
		case teamUpdateFailed(String)
		case squadUpdateFailed(String)

		var errorDescription: String? {
			switch self {
			case .teamUpdateFailed(let name):
				return "Failed to update permissions for team \(name)."
			case .squadUpdateFailed(let name):
				return "Failed to update permissions for squad \(name)."
			}
		}
	}
}
