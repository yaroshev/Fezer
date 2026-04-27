import Foundation

// ============================================================================
// CONSTITUTION
// ============================================================================
//
// Laws that either don't change or are extremely hard to change.
// Every subsystem must obey these. No exceptions, no workarounds.
//
// The core models reality. Reality has three questions:
//   WHAT  → Object   (a thing that exists)
//   WHERE → Location (where that thing is in space)
//   WHEN  → Event    (what happened to that thing in time)
//
// Everything else — tools, supplies, bundles, categories, teams,
// projects, inspections — is just a *type* of Object.
// Everything that happens — checkout, transfer, consume, inspect —
// is just a *type* of Event.
// Every connection — assignment, containment, access — is just
// a *type* of Relationship (a temporal edge between two Objects).
//
// The UI is a view. The services are views. The reports are views.
// This schema is the only truth.
// ============================================================================

// MARK: - Law

struct Law: Identifiable, Hashable, Sendable {
    let id: String
    let statement: String
    let rationale: String
}

// MARK: - The Constitution

enum Constitution {

    // -- Ontology --

    static let everythingIsAnObject = Law(
        id: "ontology.everything-is-an-object",
        statement: "Every entity in the system is an Object with a type. There are no special tables for tools, supplies, bundles, etc.",
        rationale: "One table, one set of rules, infinite extensibility. New entity types require zero schema changes."
    )

    static let threeQuestions = Law(
        id: "ontology.three-questions",
        statement: "Only three questions exist: What (Object), Where (Location), When (Event). Everything else is derived.",
        rationale: "If it doesn't answer what/where/when, it's a view, not truth."
    )

    static let relationshipsAreTemporalEdges = Law(
        id: "ontology.relationships-are-temporal-edges",
        statement: "Connections between Objects are Relationships with explicit valid_from/valid_until. A Relationship never references itself.",
        rationale: "Edges in reality have lifespans. An assignment starts and ends. A containment starts and ends."
    )

    // -- Events --

    static let eventRequiresTimeAndPlace = Law(
        id: "event.requires-time-and-place",
        statement: "An Event cannot exist without a specific time and a specific location.",
        rationale: "If the system cannot place an event in space and time, it cannot trust that the event happened."
    )

    static let eventsAreImmutable = Law(
        id: "event.immutable",
        statement: "Events are append-only. Once recorded, an Event's core fields (object_id, type, actor_id, occurred_at) never change.",
        rationale: "History cannot be rewritten. Corrections are new Events, not mutations."
    )

    // -- Locations --

    static let locationsAreAppendOnly = Law(
        id: "location.append-only",
        statement: "Locations are append-only. Current location is always the most recent record.",
        rationale: "Movement is a timeline, not a mutable field. Where something was matters as much as where it is."
    )

    // -- Tenancy --

    static let objectsBelongToOrg = Law(
        id: "tenancy.objects-belong-to-org",
        statement: "Every Object belongs to exactly one Org. There are no orphan objects.",
        rationale: "Ownership is non-negotiable. RLS enforces visibility through org membership."
    )

    static let orgMembershipIsExplicit = Law(
        id: "tenancy.membership-is-explicit",
        statement: "A user can only see/touch objects in orgs where they have an explicit org_member row.",
        rationale: "No implicit access. No leaks. Membership is the single gate."
    )

    // -- Meta --

    static let metaIsFlexibleNotStructural = Law(
        id: "meta.flexible-not-structural",
        statement: "The meta JSONB field holds type-specific attributes. Structural data (id, org_id, type, name, status) is always in columns.",
        rationale: "Index what you query. Flex what varies by type. Never promote noise into schema."
    )

    // -- All --

    static let all: [Law] = [
        everythingIsAnObject,
        threeQuestions,
        relationshipsAreTemporalEdges,
        eventRequiresTimeAndPlace,
        eventsAreImmutable,
        locationsAreAppendOnly,
        objectsBelongToOrg,
        orgMembershipIsExplicit,
        metaIsFlexibleNotStructural,
    ]
}

// MARK: - Backward compat

typealias V2Rule = Law
typealias V2Rulebook = Constitution

// MARK: - Event Location Enforcement

struct EventLocationSnapshot: Hashable, Sendable {
    let label: String?
    let siteId: UUID?
    let latitude: Double?
    let longitude: Double?
    let source: String?
    let recordedAt: Date?

    var isSpecific: Bool {
        if let label, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        if siteId != nil { return true }
        return latitude != nil && longitude != nil
    }

    init(
        label: String? = nil, siteId: UUID? = nil,
        latitude: Double? = nil, longitude: Double? = nil,
        source: String? = nil, recordedAt: Date? = nil
    ) {
        self.label = label; self.siteId = siteId
        self.latitude = latitude; self.longitude = longitude
        self.source = source; self.recordedAt = recordedAt
    }

    init(_ location: LocationRecord) {
        self.init(label: location.label, siteId: location.siteId,
                  latitude: location.lat, longitude: location.lng,
                  source: location.source, recordedAt: location.recordedAt)
    }

    init(payload: [String: JSONValue]) {
        self.init(label: payload.string("location_label") ?? payload.string("location"),
                  siteId: payload.uuid("location_site_id"),
                  latitude: payload.double("location_lat"),
                  longitude: payload.double("location_lng"),
                  source: payload.string("location_source"),
                  recordedAt: payload.date("location_recorded_at"))
    }

    func merged(into payload: [String: JSONValue]) -> [String: JSONValue] {
        var m = payload
        if let label   { m["location"] = .string(label); m["location_label"] = .string(label) }
        if let siteId  { m["location_site_id"] = .string(siteId.uuidString) }
        if let latitude  { m["location_lat"] = .number(latitude) }
        if let longitude { m["location_lng"] = .number(longitude) }
        if let source    { m["location_source"] = .string(source) }
        if let recordedAt { m["location_recorded_at"] = .string(Formatters.iso8601.string(from: recordedAt)) }
        return .compact(m)
    }
}

// MARK: - Violations

enum ConstitutionViolation: LocalizedError {
    case eventMissingLocation(law: Law, type: String, objectId: UUID)

    var errorDescription: String? {
        switch self {
        case .eventMissingLocation(let law, let type, let objectId):
            return "\(law.statement) Missing location for '\(type)' on \(objectId.uuidString)."
        }
    }
}

typealias V2RulebookViolation = ConstitutionViolation

// MARK: - Enforcement

enum EventEnforcement {
    private static let workflowOnlyTypes: Set<String> = [
        V2EventType.swapRequest.rawValue,
        V2EventType.accessRequest.rawValue,
        V2EventType.connectionRequest.rawValue,
        // Scheduling / roster — not tied to jobsite GPS at write time.
        V2EventType.schedulePublished.rawValue,
        V2EventType.scheduleConfirmed.rawValue,
        V2EventType.scheduleDeclined.rawValue,
        /// Foreman flag at safety meeting — optional site; avoid blocking on weak GPS.
        V2EventType.presenceReviewed.rawValue,
    ]

    /// Event types where we do not require GPS / a `api.location` row. Inventory lifecycle
    /// (e.g. object `created`) happens before any placement; location is optional and only
    /// attached when the user records placement or shares location elsewhere.
    private static let inventoryLifecycleTypes: Set<String> = [
        V2EventType.created.rawValue,
        V2EventType.updated.rawValue,
        V2EventType.stateChange.rawValue,
    ]

    static func enforce(
        _ event: EventRecord,
        fallbackLocation: EventLocationSnapshot?
    ) throws -> EventRecord {
        guard requiresLocation(for: event.type) else { return event }

        let snapshot = EventLocationSnapshot(payload: event.payload).isSpecific
            ? EventLocationSnapshot(payload: event.payload)
            : fallbackLocation

        guard let snapshot, snapshot.isSpecific else {
            throw ConstitutionViolation.eventMissingLocation(
                law: Constitution.eventRequiresTimeAndPlace,
                type: event.type, objectId: event.objectId
            )
        }

        var enforced = event
        enforced.payload = snapshot.merged(into: event.payload)
        return enforced
    }

    private static func requiresLocation(for type: String) -> Bool {
        if workflowOnlyTypes.contains(type) { return false }
        if inventoryLifecycleTypes.contains(type) { return false }
        if type.hasPrefix("supply_") { return false }
        return true
    }
}

typealias V2EventRules = EventEnforcement
