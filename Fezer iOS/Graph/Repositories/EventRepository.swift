import Foundation

struct EventRepository {
    private let client = SupabaseService.shared.supabaseClient
    private let locationRepository = LocationRepository()

    func list(
        objectId: UUID,
        type: V2EventType? = nil,
        limit: Int = 50,
        offset: Int = 0
    ) async throws -> [EventRecord] {
        var query = client.schema("api").from("event")
            .select(DB.evtSelect)
            .eq("object_id", value: objectId.uuidString)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }

        let data = try await query
            .order("occurred_at", ascending: false)
            .range(from: offset, to: offset + limit - 1)
            .execute()
            .data
        return try DB.decoder.decode([EventRecord].self, from: data)
    }

    func list(
        orgId: UUID,
        type: V2EventType? = nil,
        limit: Int = 50
    ) async throws -> [EventRecord] {
        var query = client.schema("api").from("event")
            .select(DB.evtSelect)
            .eq("org_id", value: orgId.uuidString)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }

        let data = try await query
            .order("occurred_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([EventRecord].self, from: data)
    }

    /// Attendance / safety board: narrow by day and optionally `object_id` (e.g. project or work_shift).
    func list(
        orgId: UUID,
        type: V2EventType,
        objectId: UUID? = nil,
        occurredAfter: Date?,
        occurredBefore: Date?,
        limit: Int = 500
    ) async throws -> [EventRecord] {
        var query = client.schema("api").from("event")
            .select(DB.evtSelect)
            .eq("org_id", value: orgId.uuidString)
            .eq("type", value: type.rawValue)
        if let objectId {
            query = query.eq("object_id", value: objectId.uuidString)
        }
        if let occurredAfter {
            query = query.gte("occurred_at", value: Formatters.iso8601.string(from: occurredAfter))
        }
        if let occurredBefore {
            query = query.lt("occurred_at", value: Formatters.iso8601.string(from: occurredBefore))
        }
        let data = try await query
            .order("occurred_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([EventRecord].self, from: data)
    }

    func list(
        type: V2EventType,
        actorId: UUID? = nil,
        limit: Int = 200
    ) async throws -> [EventRecord] {
        var query = client.schema("api").from("event")
            .select(DB.evtSelect)
            .eq("type", value: type.rawValue)
        if let actorId {
            query = query.eq("actor_id", value: actorId.uuidString)
        }

        let data = try await query
            .order("occurred_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([EventRecord].self, from: data)
    }

    func updatePayload(id: UUID, payload: [String: JSONValue]) async throws {
        try await client.schema("api").from("event")
            .update(["payload": payload])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func list(actorId: UUID, excludingTypes: [String], limit: Int = 100) async throws -> [EventRecord] {
        var query = client.schema("api").from("event")
            .select(DB.evtSelect)
            .eq("actor_id", value: actorId.uuidString)
        if !excludingTypes.isEmpty {
            let values = "(\(excludingTypes.joined(separator: ",")))"
            query = query.not("type", operator: .`in`, value: values)
        }
        let data = try await query
            .order("occurred_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([EventRecord].self, from: data)
    }

    func insert(_ event: EventRecord) async throws {
        struct Row: Encodable {
            let id: String
            let object_id: String
            let org_id: String
            let type: String
            let actor_id: String?
            let payload: [String: JSONValue]
            let occurred_at: String
        }

        let fallbackLocation: EventLocationSnapshot?
        if EventLocationSnapshot(payload: event.payload).isSpecific {
            fallbackLocation = nil
        } else {
            fallbackLocation = try await locationRepository.current(objectId: event.objectId).map(EventLocationSnapshot.init)
        }
        let enforcedEvent = try EventEnforcement.enforce(event, fallbackLocation: fallbackLocation)

        try await client.schema("api").from("event")
            .insert(
                Row(
                    id: enforcedEvent.id.uuidString,
                    object_id: enforcedEvent.objectId.uuidString,
                    org_id: enforcedEvent.orgId.uuidString,
                    type: enforcedEvent.type,
                    actor_id: enforcedEvent.actorId?.uuidString,
                    payload: enforcedEvent.payload,
                    occurred_at: Formatters.iso8601.string(from: enforcedEvent.occurredAt)
                )
            )
            .execute()
    }
}
