import Foundation

public final class PointsLedgerService {
    private var entriesByUser: [String: [PointsLedgerEntry]] = [:]

    public init() {}

    public func append(_ entry: PointsLedgerEntry) {
        var entries = entriesByUser[entry.event.userKey, default: []]
        entries.append(entry)
        entriesByUser[entry.event.userKey] = entries.sorted(by: { $0.event.occurredAt > $1.event.occurredAt })
    }

    public func ledger(for userKey: String) -> [PointsLedgerEntry] {
        return entriesByUser[userKey, default: []]
    }

    public func hasReceivedOneTimeAward(userKey: String, type: PointsEventType) -> Bool {
        return entriesByUser[userKey, default: []].contains(where: { $0.event.type == type })
    }

    public func userScore(userKey: String) -> Int {
        return entriesByUser[userKey, default: []].reduce(0) { $0 + $1.pointsAwarded }
    }

    public func allUserScores() -> [UserScore] {
        return entriesByUser.map { (key, entries) in
            let points = entries.reduce(0) { $0 + $1.pointsAwarded }
            return UserScore(userKey: key, totalPoints: points)
        }
    }
}


