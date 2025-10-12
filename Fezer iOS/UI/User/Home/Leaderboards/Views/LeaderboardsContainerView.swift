import SwiftUI

struct LeaderboardsContainerView: View {
    private let userKey: String
    private let ledger: PointsLedgerService
    private let scoring: PointsScoringEngine
    private let leaderboardService: LeaderboardService

    init(userKey: String, ledger: PointsLedgerService? = nil) {
        self.userKey = userKey
        let ledger = ledger ?? PointsLedgerService()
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
        .onAppear {
            seedDemoDataIfEmpty()
        }
    }

    private func seedDemoDataIfEmpty() {
        if ledger.allUserScores().isEmpty {
            _ = scoring.record(event: PointsEvent(userKey: userKey, type: .firstLogin))
            _ = scoring.record(event: PointsEvent(userKey: userKey, type: .clockInOnTime))
            _ = scoring.record(event: PointsEvent(userKey: userKey, type: .taskCompleted, metadata: ["task": "Welcome tour"]))
            for n in 1...5 {
                let peer = "user-\(n)"
                _ = scoring.record(event: PointsEvent(userKey: peer, type: .firstLogin))
                for _ in 0..<(n % 3 + 1) { _ = scoring.record(event: PointsEvent(userKey: peer, type: .taskCompleted)) }
            }
        }
    }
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


