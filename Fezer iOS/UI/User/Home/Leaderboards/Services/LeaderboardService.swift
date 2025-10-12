import Foundation

public final class LeaderboardService {
    private let ledger: PointsLedgerService

    public init(ledger: PointsLedgerService) {
        self.ledger = ledger
    }

    public func leaderboard(displayNameForUser: (String) -> String, limit: Int = 20) -> [LeaderboardEntry] {
        let scores = ledger.allUserScores().sorted(by: { $0.totalPoints > $1.totalPoints })
        var entries: [LeaderboardEntry] = []
        var currentRank = 0
        var lastPoints: Int? = nil
        for (index, score) in scores.enumerated() {
            if score.totalPoints != lastPoints { currentRank = index + 1; lastPoints = score.totalPoints }
            let entry = LeaderboardEntry(
                rank: currentRank,
                userKey: score.userKey,
                displayName: displayNameForUser(score.userKey),
                points: score.totalPoints
            )
            entries.append(entry)
            if entries.count >= limit { break }
        }
        return entries
    }
}


