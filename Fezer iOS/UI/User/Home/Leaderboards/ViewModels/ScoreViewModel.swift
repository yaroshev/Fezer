import Foundation

final class ScoreViewModel: ObservableObject {
    @Published private(set) var totalPoints: Int = 0
    @Published private(set) var recentEntries: [PointsLedgerEntry] = []

    private let userKey: String
    private let ledger: PointsLedgerService

    init(userKey: String, ledger: PointsLedgerService) {
        self.userKey = userKey
        self.ledger = ledger
        refresh()
    }

    func refresh() {
        recentEntries = Array(ledger.ledger(for: userKey).prefix(25))
        totalPoints = ledger.userScore(userKey: userKey)
    }
}


