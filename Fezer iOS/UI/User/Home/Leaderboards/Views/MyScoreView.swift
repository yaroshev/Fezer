import SwiftUI

struct MyScoreView: View {
    @StateObject private var viewModel: ScoreViewModel

    init(userKey: String, ledger: PointsLedgerService) {
        _viewModel = StateObject(wrappedValue: ScoreViewModel(userKey: userKey, ledger: ledger))
    }

    var body: some View {
        List {
            Section(header: Text("Total Points")) {
                Text("\(viewModel.totalPoints)").font(.largeTitle).monospacedDigit()
            }
            Section(header: Text("Recent Activity")) {
                if viewModel.recentEntries.isEmpty {
                    Text("No activity yet")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(viewModel.recentEntries) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(entry.title).font(.headline)
                                Spacer()
                                Text("+\(entry.pointsAwarded)")
                                    .font(.subheadline)
                                    .foregroundColor(.green)
                            }
                            if let details = entry.details { Text(details).font(.caption).foregroundColor(.secondary) }
                            Text(Self.dateFormatter.string(from: entry.event.occurredAt))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("My Score")
        .onAppear { viewModel.refresh() }
    }

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df
    }()
}

#Preview {
    let ledger = PointsLedgerService()
    let engine = PointsScoringEngine(ledger: ledger)
    _ = engine.record(event: PointsEvent(userKey: "me", type: .firstLogin))
    _ = engine.record(event: PointsEvent(userKey: "me", type: .taskCompleted, metadata: ["task": "Fix bug"]))
    return NavigationStack { MyScoreView(userKey: "me", ledger: ledger) }
}


