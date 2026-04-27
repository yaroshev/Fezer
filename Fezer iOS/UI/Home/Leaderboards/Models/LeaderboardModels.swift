import Foundation

// MARK: - Public model surface
//
// `PointsEventType` is a thin alias-style enum that mirrors `XPEventKind`. We keep the
// type name for backward compatibility (older call sites and persisted data still work),
// but every decision is now driven by the `XPEngine`. New code should prefer
// `XPEventKind` directly.

public typealias PointsEventType = XPEventKind

public extension XPEventKind {
    /// Awards happen at most once per `(kind, signature)` pair when this is `true`.
    var isOneTimeForUser: Bool {
        switch self {
        case .firstLogin: return true
        default:          return false
        }
    }
}

public struct PointsEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let userKey: String
    public let kind: XPEventKind
    /// Deterministic per-source key — drives idempotency. Two events with the same
    /// signature can never both award XP.
    public let signature: String
    public let occurredAt: Date
    public let metadata: [String: String]

    public init(
        id: UUID = UUID(),
        userKey: String,
        kind: XPEventKind,
        signature: String,
        occurredAt: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.userKey = userKey
        self.kind = kind
        self.signature = signature
        self.occurredAt = occurredAt
        self.metadata = metadata
    }

    // Legacy alias; older code reads `event.type`.
    public var type: XPEventKind { kind }
}

public struct PointsLedgerEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let event: PointsEvent
    public let pointsAwarded: Int
    public let baseXP: Int
    public let multipliers: XPMultipliers
    public let title: String
    public let details: String?

    public init(
        id: UUID = UUID(),
        event: PointsEvent,
        pointsAwarded: Int,
        baseXP: Int,
        multipliers: XPMultipliers,
        title: String,
        details: String? = nil
    ) {
        self.id = id
        self.event = event
        self.pointsAwarded = pointsAwarded
        self.baseXP = baseXP
        self.multipliers = multipliers
        self.title = title
        self.details = details
    }
}

public struct UserScore: Equatable, Sendable {
    public let userKey: String
    public let totalPoints: Int
}

public struct LeaderboardEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let rank: Int
    public let userKey: String
    public let displayName: String
    public let points: Int
    public let level: Int
    public let rankTier: Rank

    public init(rank: Int, userKey: String, displayName: String, points: Int) {
        self.id = userKey
        self.rank = rank
        self.userKey = userKey
        self.displayName = displayName
        self.points = points
        self.level = XPCurve.level(forXP: points)
        self.rankTier = Rank.forLevel(self.level)
    }
}

public enum LeaderboardScope: String, CaseIterable, Identifiable, Sendable {
    case today, week, month, allTime

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .today:   return "Today"
        case .week:    return "Week"
        case .month:   return "30d"
        case .allTime: return "All time"
        }
    }

    /// Inclusive lower bound; `nil` for all-time.
    public func startDate(now: Date = Date(), calendar: Calendar = .current) -> Date? {
        switch self {
        case .today:
            return calendar.startOfDay(for: now)
        case .week:
            return calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
        case .month:
            return calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
        case .allTime:
            return nil
        }
    }
}
