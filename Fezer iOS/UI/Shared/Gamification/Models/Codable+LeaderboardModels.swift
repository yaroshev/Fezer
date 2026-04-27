import Foundation

// MARK: - Persistence DTOs
//
// On-device disk format for the gamification ledger. Designed to:
//   1) Decode legacy entries (older releases used `taskCompleted` / `receivedThumbsUp` /
//      `firstLogin` and the old `clockInOnTime` legacy alias).
//   2) Encode the new `XPEventKind` cases without losing data.
//   3) Keep multipliers + signature so idempotency survives across app launches.

extension XPEventKind {
    /// Legacy on-disk strings (pre-XP refactor) → modern kind. Anything unrecognized falls
    /// back to a typed kind by raw value if possible, else `.commentary` as the most benign
    /// catch-all.
    static func decodeLegacy(_ raw: String) -> XPEventKind {
        if let direct = XPEventKind(rawValue: raw) { return direct }
        switch raw {
        case "taskCompleted":       return .taskCompletedSelf
        case "clockInOnTime":       return .commentary
        case "clock_in_on_time_legacy": return .commentary
        default:                    return .commentary
        }
    }
}

struct CodableXPMultipliers: Codable {
    let difficulty: Double
    let approval: Double
    let proof: Double
    let streak: Double
    let rarity: Double

    init(_ m: XPMultipliers) {
        self.difficulty = m.difficulty
        self.approval = m.approval
        self.proof = m.proof
        self.streak = m.streak
        self.rarity = m.rarity
    }

    func toMultipliers() -> XPMultipliers {
        var m = XPMultipliers.identity
        m.difficulty = difficulty
        m.approval = approval
        m.proof = proof
        m.streak = streak
        m.rarity = rarity
        return m
    }
}

struct CodablePointsEvent: Codable {
    let id: UUID
    let userKey: String
    let kindRaw: String
    let signature: String?
    let occurredAt: Date
    let metadata: [String: String]

    init(from event: PointsEvent) {
        self.id = event.id
        self.userKey = event.userKey
        self.kindRaw = event.kind.rawValue
        self.signature = event.signature
        self.occurredAt = event.occurredAt
        self.metadata = event.metadata
    }

    func toEvent() -> PointsEvent {
        let kind = XPEventKind.decodeLegacy(kindRaw)
        let sig = signature ?? "legacy|\(kind.rawValue)|\(userKey)|\(id.uuidString)"
        return PointsEvent(
            id: id,
            userKey: userKey,
            kind: kind,
            signature: sig,
            occurredAt: occurredAt,
            metadata: metadata
        )
    }

    // MARK: Legacy decoder support

    private enum CodingKeys: String, CodingKey {
        case id, userKey, kindRaw, signature, occurredAt, metadata
        // Legacy nested type container (pre-XP refactor saved `type: { type, key }`).
        case type
    }

    private enum LegacyTypeKeys: String, CodingKey { case type, key }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.userKey = try c.decode(String.self, forKey: .userKey)
        self.signature = try c.decodeIfPresent(String.self, forKey: .signature)
        self.occurredAt = try c.decode(Date.self, forKey: .occurredAt)
        self.metadata = try c.decodeIfPresent([String: String].self, forKey: .metadata) ?? [:]

        if let raw = try c.decodeIfPresent(String.self, forKey: .kindRaw) {
            self.kindRaw = raw
        } else if let nested = try? c.nestedContainer(keyedBy: LegacyTypeKeys.self, forKey: .type) {
            let t = (try? nested.decode(String.self, forKey: .type)) ?? "taskCompletedSelf"
            if t == "custom", let key = try? nested.decode(String.self, forKey: .key) {
                self.kindRaw = key
            } else {
                self.kindRaw = t
            }
        } else {
            self.kindRaw = "taskCompletedSelf"
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(userKey, forKey: .userKey)
        try c.encode(kindRaw, forKey: .kindRaw)
        try c.encodeIfPresent(signature, forKey: .signature)
        try c.encode(occurredAt, forKey: .occurredAt)
        try c.encode(metadata, forKey: .metadata)
        // `.type` is a legacy decode-only key — never emitted on save.
    }
}

struct CodableLedgerEntry: Codable {
    let id: UUID
    let event: CodablePointsEvent
    let pointsAwarded: Int
    let baseXP: Int?
    let multipliers: CodableXPMultipliers?
    let title: String
    let details: String?

    init(from entry: PointsLedgerEntry) {
        self.id = entry.id
        self.event = CodablePointsEvent(from: entry.event)
        self.pointsAwarded = entry.pointsAwarded
        self.baseXP = entry.baseXP
        self.multipliers = CodableXPMultipliers(entry.multipliers)
        self.title = entry.title
        self.details = entry.details
    }

    func toLedgerEntry() -> PointsLedgerEntry {
        PointsLedgerEntry(
            id: id,
            event: event.toEvent(),
            pointsAwarded: pointsAwarded,
            baseXP: baseXP ?? pointsAwarded,
            multipliers: multipliers?.toMultipliers() ?? .identity,
            title: title,
            details: details
        )
    }
}

struct CodableStreakState: Codable {
    let current: Int
    let best: Int
    let lastActionDay: Date?
    let lifetimeActionDays: Int

    init(_ s: StreakState) {
        self.current = s.current
        self.best = s.best
        self.lastActionDay = s.lastActionDay
        self.lifetimeActionDays = s.lifetimeActionDays
    }

    func toState() -> StreakState {
        StreakState(
            current: current,
            best: best,
            lastActionDay: lastActionDay,
            lifetimeActionDays: lifetimeActionDays
        )
    }
}
