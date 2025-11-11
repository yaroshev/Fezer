import SwiftUI

struct ManageMembershipsSheet: View {
	let user: User
	@Environment(\.dismiss) private var dismiss
	@StateObject private var teamManager = TeamManager.shared
	@State private var memberships: [TeamMember] = []
	@State private var isLoading = false
	@State private var errorMessage: String?
	
	var body: some View {
		NavigationView {
			List {
				if isLoading && memberships.isEmpty { ProgressView().frame(maxWidth: .infinity) }
				ForEach(memberships) { m in
					HStack {
						Text(teamName(for: m.teamId))
							.font(.body)
						Spacer()
						Button(role: .destructive) { Task { await remove(m) } } label: { Text("Remove") }
					}
				}
			}
			.navigationTitle("Team Memberships")
			.toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Close") { dismiss() } } }
		}
		.task { await load() }
	}

	private func load() async {
		isLoading = true
		do {
			if teamManager.teams.isEmpty { await teamManager.loadTeams() }
			let list = await teamManager.fetchTeamMemberships(for: user.id)
			await MainActor.run { memberships = list; isLoading = false }
		} catch {
			await MainActor.run { isLoading = false; errorMessage = error.localizedDescription }
		}
	}

	private func teamName(for id: UUID) -> String {
		if let t = teamManager.getTeam(by: id) { return t.name }
		return "Team"
	}

	private func remove(_ membership: TeamMember) async {
		_ = await teamManager.removeUser(user.id, fromTeam: membership.teamId)
		await load()
	}
}


