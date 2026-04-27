import Foundation

/// In-memory ledger keyed by user. Append-only. Idempotent on `(kind, signature)`.
public final class PointsLedgerService {
    private var entriesByUser: [String: [PointsLedgerEntry]] = [:]
    /// Fast O(1) idempotency lookup: `signatures["<userKey>|<kind>|<signature>"]`.
    private var signatures: Set<String> = []

    public init() {}

    /// Returns `false` when the entry is a duplicate of one already recorded.
    @discardableResult
    public func append(_ entry: PointsLedgerEntry) -> Bool {
        let key = signatureKey(for: entry.event)
        guard !signatures.contains(key) else { return false }
        signatures.insert(key)
        var entries = entriesByUser[entry.event.userKey, default: []]
        entries.append(entry)
        entriesByUser[entry.event.userKey] = entries.sorted(by: { $0.event.occurredAt > $1.event.occurredAt })
        return true
    }

    public func contains(signature: String, kind: XPEventKind, userKey: String) -> Bool {
        signatures.contains("\(userKey)|\(kind.rawValue)|\(signature)")
    }

    public func ledger(for userKey: String) -> [PointsLedgerEntry] {
        return entriesByUser[userKey, default: []]
    }

    public func ledger(for userKey: String, since: Date?) -> [PointsLedgerEntry] {
        let all = entriesByUser[userKey, default: []]
        guard let since else { return all }
        return all.filter { $0.event.occurredAt >= since }
    }

    public func hasReceivedOneTimeAward(userKey: String, kind: XPEventKind) -> Bool {
        return entriesByUser[userKey, default: []].contains(where: { $0.event.kind == kind })
    }

    /// Backward-compat: older code used `type` instead of `kind`.
    public func hasReceivedOneTimeAward(userKey: String, type: XPEventKind) -> Bool {
        hasReceivedOneTimeAward(userKey: userKey, kind: type)
    }

    public func userScore(userKey: String) -> Int {
        return entriesByUser[userKey, default: []].reduce(0) { $0 + $1.pointsAwarded }
    }

    public func userScore(userKey: String, since: Date?) -> Int {
        guard let since else { return userScore(userKey: userKey) }
        return entriesByUser[userKey, default: []]
            .filter { $0.event.occurredAt >= since }
            .reduce(0) { $0 + $1.pointsAwarded }
    }

    public func allUserScores(since: Date? = nil) -> [UserScore] {
        return entriesByUser.map { (key, entries) in
            let filtered = since.map { d in entries.filter { $0.event.occurredAt >= d } } ?? entries
            let points = filtered.reduce(0) { $0 + $1.pointsAwarded }
            return UserScore(userKey: key, totalPoints: points)
        }
    }

    /// Counts ledger entries today for the given user that count toward the daily target
    /// (any positive XP award that wasn't a streak/daily/rarity bonus).
    public func dailyTargetHits(for userKey: String, calendar: Calendar = .current, now: Date = Date()) -> Int {
        let start = calendar.startOfDay(for: now)
        return entriesByUser[userKey, default: []].filter {
            $0.event.occurredAt >= start && $0.pointsAwarded > 0 && Self.countsTowardDailyTarget(kind: $0.event.kind)
        }.count
    }

    public static let dailyTarget: Int = 3

    /// Snapshot dimensions for `ReliabilityService` over the last N days.
    public func reliabilityInputs(for userKey: String, days: Int = 30, streakDays: Int, calendar: Calendar = .current, now: Date = Date()) -> ReliabilityInputs {
        let since = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))
        let entries = ledger(for: userKey, since: since)
        let approved = entries.filter { $0.event.kind == .taskCompletionApproved && $0.pointsAwarded > 0 }.count
        let rejected = entries.filter { $0.event.kind == .taskCompletionRejected }.count
        let completionsTotal = entries.filter { $0.event.kind == .taskCompletedSelf || $0.event.kind == .taskCompletionApproved }.count
        let proofs = entries.filter { $0.event.kind == .proofAttached }.count
        let inspections = entries.filter { $0.event.kind == .inspectionCompleted }.count
        return ReliabilityInputs(
            approvedCount: approved,
            rejectedCount: rejected,
            completionsTotal: completionsTotal,
            proofCount: proofs,
            inspectionsCount: inspections,
            streakDays: streakDays
        )
    }

    // MARK: - Bulk seeding (used at boot when loading from disk)

    public func seed(_ entries: [PointsLedgerEntry]) {
        for entry in entries {
            let key = signatureKey(for: entry.event)
            guard !signatures.contains(key) else { continue }
            signatures.insert(key)
            var bucket = entriesByUser[entry.event.userKey, default: []]
            bucket.append(entry)
            entriesByUser[entry.event.userKey] = bucket
        }
        for (k, list) in entriesByUser {
            entriesByUser[k] = list.sorted(by: { $0.event.occurredAt > $1.event.occurredAt })
        }
    }

    public func reset(userKey: String) {
        let dropped = entriesByUser.removeValue(forKey: userKey) ?? []
        for entry in dropped {
            signatures.remove(signatureKey(for: entry.event))
        }
    }

    private func signatureKey(for event: PointsEvent) -> String {
        "\(event.userKey)|\(event.kind.rawValue)|\(event.signature)"
    }

    private static func countsTowardDailyTarget(kind: XPEventKind) -> Bool {
        switch kind {
        case .taskCompletedSelf,
             .taskCompletionApproved,
             .inspectionCompleted,
             .workSessionLogged,
             .proofAttached,
             .presenceConfirmed:
            return true
        default:
            return false
        }
    }
}
