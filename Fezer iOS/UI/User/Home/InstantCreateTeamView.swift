import SwiftUI

struct InstantCreateTeamView: View {
    @Environment(\.dismiss) private var dismiss
    let onCreated: (Team) -> Void
    @StateObject private var teamManager = TeamManager.shared

    var body: some View {
        VStack(spacing: 16) {
            ProgressView("Creating team…")
                .task { await create() }
        }
        .padding()
    }

    private func create() async {
        let team = Team(name: "New Team", description: nil, createdBy: UUID())
        let ok = await teamManager.createTeam(team)
        if ok { onCreated(team) }
        dismiss()
    }
}


