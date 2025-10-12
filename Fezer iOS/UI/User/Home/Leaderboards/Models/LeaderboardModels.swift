import Foundation

public enum PointsEventType: Equatable, Hashable {
    case clockInOnTime
    case taskCompleted
    case receivedThumbsUp
    case firstLogin
    case custom(key: String)
}

public struct PointsEvent: Identifiable, Equatable {
    public let id: UUID
    public let userKey: String
    public let type: PointsEventType
    public let occurredAt: Date
    public let metadata: [String: String]

    public init(id: UUID = UUID(), userKey: String, type: PointsEventType, occurredAt: Date = Date(), metadata: [String: String] = [:]) {
        self.id = id
        self.userKey = userKey
        self.type = type
        self.occurredAt = occurredAt
        self.metadata = metadata
    }
}

public struct PointsRule {
    public let type: PointsEventType
    public let points: Int
    public let isOneTime: Bool

    public init(type: PointsEventType, points: Int, isOneTime: Bool = false) {
        self.type = type
        self.points = points
        self.isOneTime = isOneTime
    }
}

public struct PointsLedgerEntry: Identifiable, Equatable {
    public let id: UUID
    public let event: PointsEvent
    public let pointsAwarded: Int
    public let title: String
    public let details: String?

    public init(id: UUID = UUID(), event: PointsEvent, pointsAwarded: Int, title: String, details: String? = nil) {
        self.id = id
        self.event = event
        self.pointsAwarded = pointsAwarded
        self.title = title
        self.details = details
    }
}

public struct UserScore: Equatable {
    public let userKey: String
    public let totalPoints: Int
}

public struct LeaderboardEntry: Identifiable, Equatable {
    public let id: String
    public let rank: Int
    public let userKey: String
    public let displayName: String
    public let points: Int

    public init(rank: Int, userKey: String, displayName: String, points: Int) {
        self.id = userKey
        self.rank = rank
        self.userKey = userKey
        self.displayName = displayName
        self.points = points
    }
}


