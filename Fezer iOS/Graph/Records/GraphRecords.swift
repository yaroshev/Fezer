import Foundation

// ============================================================================
// RECORDS — The 4 truth tables + 2 tenancy tables
// ============================================================================
//
// These structs are 1:1 with the database. No business logic.
// They answer: What (Object), Where (Location), When (Event),
// How connected (Relationship), Who owns (Org, OrgMember).
// ============================================================================

// MARK: - Object (api.object) — WHAT

struct ObjectRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let orgId: UUID
    let type: String
    var name: String
    var status: String
    var meta: [String: JSONValue]
    let createdBy: UUID?
    let createdAt: Date
    var updatedAt: Date

    var org: OrgRef?

    struct OrgRef: Codable, Hashable, Sendable {
        let name: String?
        let slug: String?
    }

    init(
        id: UUID = UUID(), orgId: UUID, type: String, name: String,
        status: String = "active", meta: [String: JSONValue] = [:],
        createdBy: UUID? = nil, createdAt: Date = .now, updatedAt: Date = .now,
        org: OrgRef? = nil
    ) {
        self.id = id; self.orgId = orgId; self.type = type; self.name = name
        self.status = status; self.meta = meta; self.createdBy = createdBy
        self.createdAt = createdAt; self.updatedAt = updatedAt
        self.org = org
    }

    init(
        id: UUID = UUID(), orgId: UUID, type: V2ObjectType, name: String,
        status: V2ObjectStatus = .active, meta: [String: JSONValue] = [:],
        createdBy: UUID? = nil, createdAt: Date = .now, updatedAt: Date = .now
    ) {
        self.init(id: id, orgId: orgId, type: type.rawValue, name: name,
                  status: status.rawValue, meta: meta, createdBy: createdBy,
                  createdAt: createdAt, updatedAt: updatedAt)
    }

    enum CodingKeys: String, CodingKey {
        case id, type, name, status, meta, org
        case orgId = "org_id"
        case createdBy = "created_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        orgId = try c.decode(UUID.self, forKey: .orgId)
        type = try c.decode(String.self, forKey: .type)
        name = try c.decode(String.self, forKey: .name)
        status = try c.decode(String.self, forKey: .status)
        meta = try c.decodeIfPresent([String: JSONValue].self, forKey: .meta) ?? [:]
        createdBy = try c.decodeIfPresent(UUID.self, forKey: .createdBy)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        org = try c.decodeIfPresent(OrgRef.self, forKey: .org)
    }
}

// MARK: - Location (api.location) — WHERE

struct LocationRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let objectId: UUID
    let orgId: UUID
    var lat: Double?
    var lng: Double?
    var label: String?
    var siteId: UUID?
    var source: String
    let recordedBy: UUID?
    let recordedAt: Date

    init(
        id: UUID = UUID(), objectId: UUID, orgId: UUID,
        lat: Double? = nil, lng: Double? = nil, label: String? = nil,
        siteId: UUID? = nil, source: String = "manual",
        recordedBy: UUID? = nil, recordedAt: Date = .now
    ) {
        self.id = id; self.objectId = objectId; self.orgId = orgId
        self.lat = lat; self.lng = lng; self.label = label
        self.siteId = siteId; self.source = source
        self.recordedBy = recordedBy; self.recordedAt = recordedAt
    }

    init(
        id: UUID = UUID(), objectId: UUID, orgId: UUID,
        lat: Double? = nil, lng: Double? = nil, label: String? = nil,
        siteId: UUID? = nil, source: V2LocationSource = .manual,
        recordedBy: UUID? = nil, recordedAt: Date = .now
    ) {
        self.init(id: id, objectId: objectId, orgId: orgId,
                  lat: lat, lng: lng, label: label, siteId: siteId,
                  source: source.rawValue, recordedBy: recordedBy, recordedAt: recordedAt)
    }

    enum CodingKeys: String, CodingKey {
        case id, lat, lng, label, source
        case objectId = "object_id"
        case orgId = "org_id"
        case siteId = "site_id"
        case recordedBy = "recorded_by"
        case recordedAt = "recorded_at"
    }
}

// MARK: - Event (api.event) — WHEN

struct EventRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let objectId: UUID
    let orgId: UUID
    let type: String
    let actorId: UUID?
    var payload: [String: JSONValue]
    let occurredAt: Date

    init(
        id: UUID = UUID(), objectId: UUID, orgId: UUID, type: String,
        actorId: UUID? = nil, payload: [String: JSONValue] = [:],
        occurredAt: Date = .now
    ) {
        self.id = id; self.objectId = objectId; self.orgId = orgId
        self.type = type; self.actorId = actorId
        self.payload = payload; self.occurredAt = occurredAt
    }

    init(
        id: UUID = UUID(), objectId: UUID, orgId: UUID, type: V2EventType,
        actorId: UUID? = nil, payload: [String: JSONValue] = [:],
        occurredAt: Date = .now
    ) {
        self.init(id: id, objectId: objectId, orgId: orgId,
                  type: type.rawValue, actorId: actorId,
                  payload: payload, occurredAt: occurredAt)
    }

    enum CodingKeys: String, CodingKey {
        case id, type, payload
        case objectId = "object_id"
        case orgId = "org_id"
        case actorId = "actor_id"
        case occurredAt = "occurred_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        objectId = try c.decode(UUID.self, forKey: .objectId)
        orgId = try c.decode(UUID.self, forKey: .orgId)
        type = try c.decode(String.self, forKey: .type)
        actorId = try c.decodeIfPresent(UUID.self, forKey: .actorId)
        payload = try c.decodeIfPresent([String: JSONValue].self, forKey: .payload) ?? [:]
        occurredAt = try c.decode(Date.self, forKey: .occurredAt)
    }
}

// MARK: - Relationship (api.relationship) — CONNECTIONS

struct RelationshipRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let subjectId: UUID
    let predicate: String
    let targetId: UUID
    let orgId: UUID
    let createdBy: UUID?
    let validFrom: Date
    var validUntil: Date?
    var meta: [String: JSONValue]
    let createdAt: Date

    init(
        id: UUID = UUID(), subjectId: UUID, predicate: String,
        targetId: UUID, orgId: UUID, createdBy: UUID? = nil,
        validFrom: Date = .now, validUntil: Date? = nil,
        meta: [String: JSONValue] = [:], createdAt: Date = .now
    ) {
        self.id = id; self.subjectId = subjectId; self.predicate = predicate
        self.targetId = targetId; self.orgId = orgId; self.createdBy = createdBy
        self.validFrom = validFrom; self.validUntil = validUntil
        self.meta = meta; self.createdAt = createdAt
    }

    init(
        id: UUID = UUID(), subjectId: UUID, predicate: V2RelationshipType,
        targetId: UUID, orgId: UUID, createdBy: UUID? = nil,
        validFrom: Date = .now, validUntil: Date? = nil,
        meta: [String: JSONValue] = [:], createdAt: Date = .now
    ) {
        self.init(id: id, subjectId: subjectId, predicate: predicate.rawValue,
                  targetId: targetId, orgId: orgId, createdBy: createdBy,
                  validFrom: validFrom, validUntil: validUntil,
                  meta: meta, createdAt: createdAt)
    }

    enum CodingKeys: String, CodingKey {
        case id, predicate, meta
        case subjectId = "subject_id"
        case targetId = "target_id"
        case orgId = "org_id"
        case createdBy = "created_by"
        case validFrom = "valid_from"
        case validUntil = "valid_until"
        case createdAt = "created_at"
    }
}

// MARK: - Org (api.org) — TENANCY

struct OrgRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var slug: String
    var imageUrl: String?
    var parentId: UUID?
    let createdBy: UUID
    let createdAt: Date
    var updatedAt: Date
    /// Org-level JSONB (`statement`, `address`, `phone`, …) — v2 graph.
    var meta: [String: JSONValue]

    enum CodingKeys: String, CodingKey {
        case id, name, slug, meta
        case imageUrl = "image_url"
        case parentId = "parent_id"
        case createdBy = "created_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(
        id: UUID,
        name: String,
        slug: String,
        imageUrl: String?,
        parentId: UUID?,
        createdBy: UUID,
        createdAt: Date,
        updatedAt: Date,
        meta: [String: JSONValue] = [:]
    ) {
        self.id = id
        self.name = name
        self.slug = slug
        self.imageUrl = imageUrl
        self.parentId = parentId
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.meta = meta
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        slug = try c.decode(String.self, forKey: .slug)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        parentId = try c.decodeIfPresent(UUID.self, forKey: .parentId)
        createdBy = try c.decode(UUID.self, forKey: .createdBy)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        meta = try c.decodeIfPresent([String: JSONValue].self, forKey: .meta) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(slug, forKey: .slug)
        try c.encodeIfPresent(imageUrl, forKey: .imageUrl)
        try c.encodeIfPresent(parentId, forKey: .parentId)
        try c.encode(createdBy, forKey: .createdBy)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(updatedAt, forKey: .updatedAt)
        try c.encode(meta, forKey: .meta)
    }
}

// MARK: - OrgMember (api.org_member) — MEMBERSHIP

struct OrgMemberRecord: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let orgId: UUID
    let userId: UUID
    var role: OrgRole
    let joinedAt: Date

    var user: UserRef?

    struct UserRef: Codable, Hashable, Sendable {
        let firstName: String?
        let lastName: String?
        let email: String?
        let avatarUrl: String?

        enum CodingKeys: String, CodingKey {
            case firstName = "first_name"
            case lastName = "last_name"
            case email
            case avatarUrl = "avatar_url"
        }

        var displayName: String {
            [firstName, lastName].compactMap { $0 }.joined(separator: " ")
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, role, user
        case orgId = "org_id"
        case userId = "user_id"
        case joinedAt = "joined_at"
    }
}

// MARK: - Short aliases

typealias Obj = ObjectRecord
typealias Loc = LocationRecord
typealias Evt = EventRecord
typealias Edge = RelationshipRecord
typealias Org = OrgRecord
typealias OrgMember = OrgMemberRecord
