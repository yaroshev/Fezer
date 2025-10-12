import SwiftUI

struct LeaderboardListView: View {
    @StateObject private var viewModel: LeaderboardViewModel

    init(leaderboardService: LeaderboardService, displayNameProvider: @escaping (String) -> String) {
        _viewModel = StateObject(wrappedValue: LeaderboardViewModel(leaderboardService: leaderboardService, displayNameProvider: displayNameProvider))
    }

    var body: some View {
        List(viewModel.entries) { entry in
            HStack(spacing: 12) {
                Text("\(entry.rank)")
                    .font(.headline)
                    .frame(width: 28, alignment: .trailing)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.displayName).font(.headline)
                    Text(entry.userKey).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Text("\(entry.points)")
                    .font(.headline)
            }
        }
        .listStyle(.plain)
        .navigationTitle("Leaderboard")
        .onAppear { viewModel.refresh() }
    }
}

#Preview {
    let ledger = PointsLedgerService()
    let engine = PointsScoringEngine(ledger: ledger)
    for idx in 1...12 {
        let key = "user-\(idx)"
        _ = engine.record(event: PointsEvent(userKey: key, type: .firstLogin))
        for _ in 0..<(idx % 5) { _ = engine.record(event: PointsEvent(userKey: key, type: .taskCompleted)) }
    }
    let svc = LeaderboardService(ledger: ledger)
    return NavigationStack { LeaderboardListView(leaderboardService: svc, displayNameProvider: { $0 }) }
}


