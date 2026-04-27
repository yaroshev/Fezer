import Foundation

public final class LeaderboardService {
    private let ledger: PointsLedgerService

    public init(ledger: PointsLedgerService) {
        self.ledger = ledger
    }

    public func leaderboard(
        scope: LeaderboardScope = .allTime,
        displayNameForUser: (String) -> String,
        limit: Int = 50,
        now: Date = Date()
    ) -> [LeaderboardEntry] {
        let since = scope.startDate(now: now)
        let scores = ledger.allUserScores(since: since)
            .filter { $0.totalPoints > 0 }
            .sorted(by: { $0.totalPoints > $1.totalPoints })

        var entries: [LeaderboardEntry] = []
        var currentRank = 0
        var lastPoints: Int? = nil
        for (index, score) in scores.enumerated() {
            if score.totalPoints != lastPoints {
                currentRank = index + 1
                lastPoints = score.totalPoints
            }
            entries.append(LeaderboardEntry(
                rank: currentRank,
                userKey: score.userKey,
                displayName: displayNameForUser(score.userKey),
                points: score.totalPoints
            ))
            if entries.count >= limit { break }
        }
        return entries
    }
}
