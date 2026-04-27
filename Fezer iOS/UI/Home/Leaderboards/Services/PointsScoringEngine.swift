import Foundation

/// Thin facade over `XPEngine`. Records an XP award + persists to the ledger.
///
/// Idempotency: the underlying ledger refuses duplicates by `(kind, signature)`. Callers can
/// safely retry the same source event without inflating the score.
public final class PointsScoringEngine {
    private let ledger: PointsLedgerService

    public init(ledger: PointsLedgerService) {
        self.ledger = ledger
    }

    @discardableResult
    public func record(_ inputs: XPInputs) -> PointsLedgerEntry? {
        if inputs.kind.isOneTimeForUser,
           ledger.hasReceivedOneTimeAward(userKey: inputs.userKey, kind: inputs.kind) {
            return nil
        }
        if ledger.contains(signature: inputs.sourceKey, kind: inputs.kind, userKey: inputs.userKey) {
            return nil
        }
        guard let record = XPEngine.compute(inputs) else { return nil }
        let event = PointsEvent(
            userKey: record.userKey,
            kind: record.kind,
            signature: inputs.sourceKey,
            occurredAt: record.occurredAt,
            metadata: Self.metadata(for: inputs)
        )
        let detail = record.detail ?? Self.details(for: event)
        let entry = PointsLedgerEntry(
            event: event,
            pointsAwarded: record.totalXP,
            baseXP: record.baseXP,
            multipliers: record.multipliers,
            title: record.title,
            details: detail
        )
        guard ledger.append(entry) else { return nil }
        return entry
    }

    private static func metadata(for input: XPInputs) -> [String: String] {
        var m: [String: String] = [:]
        if let h = input.estimatedHours { m["estimated_hours"] = String(h) }
        if let h = input.hours { m["hours"] = String(h) }
        if let d = input.detail { m["detail"] = d }
        if input.hasPhoto { m["proof_photo"] = "1" }
        if input.hasComment { m["proof_comment"] = "1" }
        if input.streakDays > 0 { m["streak_days"] = String(input.streakDays) }
        return m
    }

    private static func details(for event: PointsEvent) -> String? {
        if let d = event.metadata["detail"], !d.isEmpty { return d }
        switch event.kind {
        case .workSessionLogged:
            if let h = event.metadata["hours"] { return "\(h) h" }
        case .commentary:
            if let task = event.metadata["task"] { return "Task: \(task)" }
        default: break
        }
        return nil
    }
}
