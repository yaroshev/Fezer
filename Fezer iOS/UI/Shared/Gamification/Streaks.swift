import Foundation

/// Daily streak ledger. One verified action per calendar day → streak +1.
/// Two-day gap or longer breaks the streak (resets to 1 on the next action).
///
/// Pure value type — `GamificationManager` owns persistence.
public struct StreakState: Codable, Equatable, Sendable {
    public var current: Int
    public var best: Int
    /// Date (start-of-day, UTC) of the last action that counted toward the streak.
    public var lastActionDay: Date?
    /// Cumulative days that have ever counted (for reliability denominator).
    public var lifetimeActionDays: Int

    public init(current: Int = 0, best: Int = 0, lastActionDay: Date? = nil, lifetimeActionDays: Int = 0) {
        self.current = current
        self.best = best
        self.lastActionDay = lastActionDay
        self.lifetimeActionDays = lifetimeActionDays
    }

    public static let empty = StreakState()
}

public enum StreakOutcome: Equatable, Sendable {
    case unchanged
    case incremented(days: Int)
    case milestoneReached(days: Int)
    case reset(days: Int)

    public var newStreak: Int {
        switch self {
        case .unchanged: return -1
        case .incremented(let d), .milestoneReached(let d), .reset(let d): return d
        }
    }
}

public enum StreakService {
    /// Updates the streak with an action timestamp. Returns the new state and a description
    /// of what changed (for milestone bonuses, animations, etc.).
    public static func register(action at: Date, state: StreakState, calendar: Calendar = .current) -> (state: StreakState, outcome: StreakOutcome) {
        let actionDay = calendar.startOfDay(for: at)
        var newState = state

        guard let lastDay = state.lastActionDay else {
            newState.current = 1
            newState.best = max(newState.best, 1)
            newState.lastActionDay = actionDay
            newState.lifetimeActionDays += 1
            let outcome: StreakOutcome = XPStreak.milestones.contains(1)
                ? .milestoneReached(days: 1)
                : .incremented(days: 1)
            return (newState, outcome)
        }

        let lastStart = calendar.startOfDay(for: lastDay)
        let dayDelta = calendar.dateComponents([.day], from: lastStart, to: actionDay).day ?? 0

        if dayDelta == 0 {
            // Same day — already counted.
            return (state, .unchanged)
        } else if dayDelta == 1 {
            newState.current += 1
            newState.best = max(newState.best, newState.current)
            newState.lastActionDay = actionDay
            newState.lifetimeActionDays += 1
            let isMilestone = XPStreak.milestones.contains(newState.current)
            return (newState, isMilestone ? .milestoneReached(days: newState.current) : .incremented(days: newState.current))
        } else {
            // Gap > 1 day — reset to 1.
            newState.current = 1
            newState.best = max(newState.best, 1)
            newState.lastActionDay = actionDay
            newState.lifetimeActionDays += 1
            return (newState, .reset(days: 1))
        }
    }

    /// Lazily decay a stale streak when checked at a later date — used at app open so the UI
    /// shows the *real* streak (yesterday's "7 days" should drop to 0 if today missed yesterday).
    public static func decayed(state: StreakState, at now: Date, calendar: Calendar = .current) -> StreakState {
        guard let lastDay = state.lastActionDay else { return state }
        let today = calendar.startOfDay(for: now)
        let lastStart = calendar.startOfDay(for: lastDay)
        let delta = calendar.dateComponents([.day], from: lastStart, to: today).day ?? 0
        if delta >= 2 {
            var copy = state
            copy.current = 0
            return copy
        }
        return state
    }
}
