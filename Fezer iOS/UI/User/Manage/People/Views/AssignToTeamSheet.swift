import SwiftUI

struct AssignToTeamSheet: View {
	let user: User
	var onAssigned: () -> Void = {}
	
	@Environment(\.dismiss) private var dismiss
	@StateObject private var teamManager = TeamManager.shared
	@State private var searchText = ""
	@State private var isAssigning = false
	
	var body: some View {
		NavigationView {
			List {
				ForEach(filteredTeams) { team in
					Button {
						Task { await assign(team) }
					} label: {
						HStack {
							Text(team.name)
								.font(.body)
							Spacer()
							if isAssigning { ProgressView() }
						}
					}
				}
			}
			.navigationTitle("Assign to Team")
			.searchable(text: $searchText)
			.toolbar {
				ToolbarItem(placement: .navigationBarLeading) { Button("Close") { dismiss() } }
			}
		}
		.task {
			if teamManager.teams.isEmpty { await teamManager.loadTeams() }
		}
	}
	
	private var filteredTeams: [Team] {
		guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return teamManager.teams }
		return teamManager.teams.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
	}

	private func assign(_ team: Team) async {
		isAssigning = true
		let success = await teamManager.addTeamMember(teamId: team.id, userId: user.id)
		isAssigning = false
		if success {
			onAssigned()
			dismiss()
		}
	}
}


