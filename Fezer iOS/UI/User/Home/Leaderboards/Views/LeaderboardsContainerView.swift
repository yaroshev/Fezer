import SwiftUI

struct LeaderboardsContainerView: View {
    private let userKey: String
    private let ledger: PointsLedgerService
    private let scoring: PointsScoringEngine
    private let leaderboardService: LeaderboardService

    init(userKey: String, ledger: PointsLedgerService? = nil) {
        self.userKey = userKey
        let ledger = ledger ?? GamificationManager.shared.ledger
        self.ledger = ledger
        self.scoring = PointsScoringEngine(ledger: ledger)
        self.leaderboardService = LeaderboardService(ledger: ledger)
    }

    var body: some View {
        TabView {
            NavigationStack { MyScoreView(userKey: userKey, ledger: ledger) }
                .tabItem { Label("My Score", systemImage: "person.crop.circle") }
            NavigationStack { LeaderboardListView(leaderboardService: leaderboardService, displayNameProvider: { $0 }) }
                .tabItem { Label("Leaderboard", systemImage: "list.number") }
            NavigationStack { PointsRulesView() }
                .tabItem { Label("Rules", systemImage: "list.bullet") }
        }
        .onAppear { /* no-op: using shared ledger */ }
    }

    private func seedDemoDataIfEmpty() { }
}

private struct PointsRulesView: View {
    var body: some View {
        List {
            Section(header: Text("Default Rules")) {
                ruleRow(name: "Clock in on time", points: 2)
                ruleRow(name: "Complete a task", points: 2)
                ruleRow(name: "Receive a thumbs up", points: 1)
                ruleRow(name: "First login (one-time)", points: 5)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Points Rules")
    }

    private func ruleRow(name: String, points: Int) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text("+\(points)")
                .foregroundColor(.green)
        }
    }
}

#Preview {
    LeaderboardsContainerView(userKey: "me")
}


