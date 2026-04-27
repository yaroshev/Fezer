import Foundation

/// Pure projection layer over the ledger. No state of its own — given the same ledger,
/// always returns the same `[QuestProgress]`. Cheap to call on every record() pass.
public final class QuestService {
    private let ledger: PointsLedgerService
    private let catalog: QuestCatalog

    public init(ledger: PointsLedgerService, catalog: QuestCatalog = .shared) {
        self.ledger = ledger
        self.catalog = catalog
    }

    public func allProgress(
        for userKey: String,
        streakDays: Int,
        level: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [QuestProgress] {
        catalog.all.map { quest in
            progress(for: quest, userKey: userKey, streakDays: streakDays, level: level, now: now, calendar: calendar)
        }
    }

    public func progress(
        for quest: Quest,
        userKey: String,
        streakDays: Int,
        level: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> QuestProgress {
        let windowStart = QuestPeriod.windowStart(for: quest.cadence, now: now, calendar: calendar)
        let entries = ledger.ledger(for: userKey, since: windowStart)

        let (current, target) = evaluate(
            trigger: quest.trigger,
            entries: entries,
            streakDays: streakDays,
            level: level
        )

        let claimSourceKey = QuestPeriod.claimSourceKey(quest: quest, now: now, calendar: calendar)
        let claimedEntry = ledger.ledger(for: userKey).first { entry in
            entry.event.kind == .questCompleted && entry.event.signature == claimSourceKey
        }

        return QuestProgress(
            quest: quest,
            current: current,
            target: target,
            claimed: claimedEntry != nil,
            claimedAt: claimedEntry?.event.occurredAt,
            claimSourceKey: claimSourceKey
        )
    }

    /// Returns quests that are complete AND not yet claimed for the current period.
    public func unclaimedComplete(
        for userKey: String,
        streakDays: Int,
        level: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [QuestProgress] {
        allProgress(for: userKey, streakDays: streakDays, level: level, now: now, calendar: calendar)
            .filter { $0.isComplete && !$0.claimed }
    }

    // MARK: - Trigger evaluation

    private func evaluate(
        trigger: QuestTrigger,
        entries: [PointsLedgerEntry],
        streakDays: Int,
        level: Int
    ) -> (current: Double, target: Double) {
        switch trigger {
        case let .ledgerCount(kinds, target):
            let count = entries.filter { kinds.contains($0.event.kind) && $0.pointsAwarded > 0 }.count
            return (Double(count), Double(target))

        case let .approvedTasks(target):
            // Distinct task ids derived from the source key shape `task.approved.<uuid>`.
            let ids = Set(entries.compactMap { entry -> String? in
                guard entry.event.kind == .taskCompletionApproved else { return nil }
                let prefix = "task.approved."
                guard entry.event.signature.hasPrefix(prefix) else { return nil }
                return String(entry.event.signature.dropFirst(prefix.count))
            })
            return (Double(ids.count), Double(target))

        case let .loggedHours(target):
            let hours = entries
                .filter { $0.event.kind == .workSessionLogged }
                .reduce(0.0) { sum, entry in
                    if let raw = entry.event.metadata["hours"], let h = Double(raw) {
                        return sum + min(h, 8) // mirror engine cap so display matches awarded XP
                    }
                    return sum
                }
            return (hours, target)

        case let .streakReaches(days):
            return (Double(min(streakDays, days)), Double(days))

        case let .levelReaches(targetLevel):
            return (Double(min(level, targetLevel)), Double(targetLevel))
        }
    }
}
