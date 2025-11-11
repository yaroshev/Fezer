import Foundation

// MARK: - Codable support for Leaderboard models

extension PointsEventType: Codable {
    private enum CodingKeys: String, CodingKey { case type, key }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .clockInOnTime:
            try container.encode("clockInOnTime", forKey: .type)
        case .taskCompleted:
            try container.encode("taskCompleted", forKey: .type)
        case .receivedThumbsUp:
            try container.encode("receivedThumbsUp", forKey: .type)
        case .firstLogin:
            try container.encode("firstLogin", forKey: .type)
        case .custom(let key):
            try container.encode("custom", forKey: .type)
            try container.encode(key, forKey: .key)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "clockInOnTime": self = .clockInOnTime
        case "taskCompleted": self = .taskCompleted
        case "receivedThumbsUp": self = .receivedThumbsUp
        case "firstLogin": self = .firstLogin
        case "custom":
            let key = try container.decode(String.self, forKey: .key)
            self = .custom(key: key)
        default:
            self = .custom(key: type)
        }
    }
}

// Note: We intentionally do not add Codable conformance to PointsEvent or PointsLedgerEntry here,
// since synthesis only occurs in the same file as the type declaration. Use DTOs below instead.

// MARK: - DTO fallbacks when direct Codable fails (older Swift toolchains)

struct CodableLedgerEntry: Codable {
    let id: UUID
    let event: CodablePointsEvent
    let pointsAwarded: Int
    let title: String
    let details: String?

    init(from entry: PointsLedgerEntry) {
        self.id = entry.id
        self.event = CodablePointsEvent(from: entry.event)
        self.pointsAwarded = entry.pointsAwarded
        self.title = entry.title
        self.details = entry.details
    }

    func toLedgerEntry() -> PointsLedgerEntry {
        PointsLedgerEntry(
            id: id,
            event: event.toEvent(),
            pointsAwarded: pointsAwarded,
            title: title,
            details: details
        )
    }
}

struct CodablePointsEvent: Codable {
    let id: UUID
    let userKey: String
    let type: PointsEventType
    let occurredAt: Date
    let metadata: [String: String]

    init(from event: PointsEvent) {
        self.id = event.id
        self.userKey = event.userKey
        self.type = event.type
        self.occurredAt = event.occurredAt
        self.metadata = event.metadata
    }

    func toEvent() -> PointsEvent {
        PointsEvent(id: id, userKey: userKey, type: type, occurredAt: occurredAt, metadata: metadata)
    }
}


