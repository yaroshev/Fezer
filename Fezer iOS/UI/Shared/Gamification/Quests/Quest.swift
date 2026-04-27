import Foundation

// MARK: - Quest model
//
// Quests are *projections of the existing ledger* — they don't own state.
// Progress is computed at read time by walking the ledger inside a time window.
// Auto-claim happens after every `GamificationManager.record(...)` call: any quest
// whose target is met fires a `.questCompleted` XP event with a signed sourceKey
// (`quest.<id>.day.YYYYMMDD` / `.week.YYYYwWW` / `.lifetime`). The ledger's
// idempotency guard stops double-claims forever.
//
// Why not store quest state separately? Because the ledger is already the
// append-only source of truth. Anything else drifts.

public enum QuestCadence: String, Codable, Sendable, Equatable {
    case daily
    case weekly
    case lifetime

    public var label: String {
        switch self {
        case .daily:    return "Daily"
        case .weekly:   return "Weekly"
        case .lifetime: return "Mastery"
        }
    }

    public var resetCopy: String {
        switch self {
        case .daily:    return "Resets daily"
        case .weekly:   return "Resets weekly"
        case .lifetime: return "One-time"
        }
    }
}

/// What counts toward a quest. All triggers are evaluated against the ledger.
public enum QuestTrigger: Sendable, Equatable {
    /// Count ledger entries with kind in the given set, awarded > 0.
    case ledgerCount(kinds: Set<XPEventKind>, target: Int)
    /// Count distinct task ids that ever earned an approved completion.
    case approvedTasks(target: Int)
    /// Sum of logged hours (capped per session in the engine, but raw hours here).
    case loggedHours(target: Double)
    /// Reach a streak length.
    case streakReaches(days: Int)
    /// Reach a level.
    case levelReaches(level: Int)
}

public struct Quest: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let detail: String
    public let icon: String
    public let cadence: QuestCadence
    public let trigger: QuestTrigger
    public let rewardXP: Int
    /// What the user can tap to make progress on this quest right now.
    /// `passive` for things that progress without a direct action (streak length, level).
    public let action: QuestAction

    public init(
        id: String,
        title: String,
        detail: String,
        icon: String,
        cadence: QuestCadence,
        trigger: QuestTrigger,
        rewardXP: Int,
        action: QuestAction
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.icon = icon
        self.cadence = cadence
        self.trigger = trigger
        self.rewardXP = rewardXP
        self.action = action
    }
}

// MARK: - Progress projection (consumed by UI + claim loop)

public struct QuestProgress: Identifiable, Equatable, Sendable {
    public let quest: Quest
    public let current: Double
    public let target: Double
    public let claimed: Bool
    public let claimedAt: Date?
    /// Stable per-period claim signature (idempotency key fed to the ledger).
    public let claimSourceKey: String

    public var id: String { quest.id + "|" + claimSourceKey }

    public var isComplete: Bool { current >= target }

    public var fraction: Double {
        guard target > 0 else { return 0 }
        return min(1.0, current / target)
    }

    public var displayCurrent: String {
        if target.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(min(current, target)))
        }
        return String(format: "%.1f", min(current, target))
    }

    public var displayTarget: String {
        if target.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(target))
        }
        return String(format: "%.1f", target)
    }
}

// MARK: - Period helpers (deterministic, locale-stable)

public enum QuestPeriod {
    /// `YYYYMMDD` for the start of the calendar day.
    public static func dayKey(at date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    /// `YYYYwWW` ISO week number — locale-independent so weeks line up across users.
    public static func weekKey(at date: Date) -> String {
        var iso = Calendar(identifier: .iso8601)
        iso.firstWeekday = 2 // Monday
        iso.minimumDaysInFirstWeek = 4
        let comps = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04dw%02d", comps.yearForWeekOfYear ?? 0, comps.weekOfYear ?? 0)
    }

    /// Inclusive lower bound for a quest's evaluation window.
    public static func windowStart(for cadence: QuestCadence, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        switch cadence {
        case .daily:
            return calendar.startOfDay(for: now)
        case .weekly:
            var iso = Calendar(identifier: .iso8601)
            iso.firstWeekday = 2
            iso.minimumDaysInFirstWeek = 4
            let comps = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
            return iso.date(from: comps)
        case .lifetime:
            return nil
        }
    }

    public static func claimSourceKey(quest: Quest, now: Date = Date(), calendar: Calendar = .current) -> String {
        switch quest.cadence {
        case .daily:    return "quest.\(quest.id).day.\(dayKey(at: now, calendar: calendar))"
        case .weekly:   return "quest.\(quest.id).week.\(weekKey(at: now))"
        case .lifetime: return "quest.\(quest.id).lifetime"
        }
    }
}
