import Foundation

struct ObjectRepository {
    /// Shared with `ObjectRepository+Tasks` in a separate file; must not be `private`.
    let client = SupabaseService.shared.supabaseClient

    func list(
        type: V2ObjectType? = nil,
        excludeArchived: Bool = true,
        limit: Int = 50,
        offset: Int = 0
    ) async throws -> [ObjectRecord] {
        var query = client.schema("api").from("object").select(DB.objSelect)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }
        if excludeArchived {
            query = query.neq("status", value: "archived")
        }

        let data = try await query
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + limit - 1)
            .execute()
            .data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    /// Objects in a single org (RLS still applies; used to scope UI to active company profile).
    func list(
        orgId: UUID,
        type: V2ObjectType? = nil,
        excludeArchived: Bool = true,
        limit: Int = 500,
        offset: Int = 0
    ) async throws -> [ObjectRecord] {
        var query = client.schema("api").from("object").select(DB.objSelect)
            .eq("org_id", value: orgId.uuidString)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }
        if excludeArchived {
            query = query.neq("status", value: "archived")
        }

        let data = try await query
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + limit - 1)
            .execute()
            .data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func get(id: UUID) async throws -> ObjectRecord? {
        let data = try await client.schema("api").from("object")
            .select(DB.objSelect)
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
            .data
        return try DB.decoder.decode([ObjectRecord].self, from: data).first
    }

    func get(qrCode: String, type: V2ObjectType? = nil) async throws -> ObjectRecord? {
        var query = client.schema("api").from("object")
            .select(DB.objSelect)
            .ilike("meta->>qr_code", pattern: qrCode)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }

        let data = try await query.limit(1).execute().data
        return try DB.decoder.decode([ObjectRecord].self, from: data).first
    }

    func listVia(
        predicate: V2RelationshipType,
        targetId: UUID,
        type: V2ObjectType? = nil
    ) async throws -> [ObjectRecord] {
        struct IdRow: Decodable {
            let subject_id: String
        }

        let relData = try await client.schema("api").from("relationship")
            .select("subject_id")
            .eq("predicate", value: predicate.rawValue)
            .eq("target_id", value: targetId.uuidString)
            .is("valid_until", value: nil)
            .execute()
            .data
        let ids = try JSONDecoder().decode([IdRow].self, from: relData).map(\.subject_id)
        guard !ids.isEmpty else { return [] }

        let idList = "(\(ids.joined(separator: ",")))"
        var query = client.schema("api").from("object")
            .select(DB.objSelect)
            .neq("status", value: "archived")
            .filter("id", operator: "in", value: idList)
        if let type {
            query = query.eq("type", value: type.rawValue)
        }

        let data = try await query.order("name").execute().data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func search(type: V2ObjectType, query: String, limit: Int) async throws -> [ObjectRecord] {
        let data = try await client.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: type.rawValue)
            .ilike("name", pattern: "%\(query)%")
            .order("name")
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func searchByName(_ query: String, type: V2ObjectType? = nil, limit: Int = 10) async throws -> [ObjectRecord] {
        var q = client.schema("api").from("object")
            .select(DB.objSelect)
            .ilike("name", pattern: "%\(query)%")
            .neq("status", value: "archived")
        if let type { q = q.eq("type", value: type.rawValue) }
        let data = try await q.order("name").limit(limit).execute().data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func searchProjects(query: String, includeArchived: Bool = false, limit: Int = 200) async throws -> [ObjectRecord] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        let pattern = "%\(q)%"
        var base = client.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.project.rawValue)
            .or("name.ilike.\(pattern),meta->>location.ilike.\(pattern),meta->>description.ilike.\(pattern)")
        if !includeArchived {
            base = base.neq("status", value: V2ObjectStatus.archived.rawValue)
        }
        let data = try await base
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func listByProject(projectId: UUID, type: V2ObjectType? = nil, limit: Int = 200) async throws -> [ObjectRecord] {
        var q = client.schema("api").from("object")
            .select(DB.objSelect)
            .eq("meta->>project_id", value: projectId.uuidString)
            .neq("status", value: "archived")
        if let type { q = q.eq("type", value: type.rawValue) }
        let data = try await q.order("name").limit(limit).execute().data
        return try DB.decoder.decode([ObjectRecord].self, from: data)
    }

    func checkoutIfAvailable(_ object: ObjectRecord) async throws -> ObjectRecord? {
        struct Payload: Encodable {
            let name: String
            let status: String
            let meta: [String: JSONValue]
        }

        let response = try await client.schema("api").from("object")
            .update(Payload(name: object.name, status: object.status, meta: object.meta))
            .eq("id", value: object.id.uuidString)
            .eq("status", value: V2ObjectStatus.active.rawValue)
            .select(DB.objSelect)
            .execute()

        let objects = try DB.decoder.decode([ObjectRecord].self, from: response.data)
        return objects.first
    }

    func insert(_ object: ObjectRecord) async throws {
        struct Row: Encodable {
            let id: String
            let org_id: String
            let type: String
            let name: String
            let status: String
            let meta: [String: JSONValue]
            let created_by: String?
            let created_at: String
        }

        try await client.schema("api").from("object")
            .insert(
                Row(
                    id: object.id.uuidString,
                    org_id: object.orgId.uuidString,
                    type: object.type,
                    name: object.name,
                    status: object.status,
                    meta: object.meta,
                    created_by: object.createdBy?.uuidString,
                    created_at: Formatters.iso8601.string(from: object.createdAt)
                )
            )
            .execute()
    }

    func update(_ object: ObjectRecord) async throws {
        struct Row: Encodable {
            let name: String
            let status: String
            let meta: [String: JSONValue]
            let org_id: String
        }

        try await client.schema("api").from("object")
            .update(Row(
                name: object.name,
                status: object.status,
                meta: object.meta,
                org_id: object.orgId.uuidString
            ))
            .eq("id", value: object.id.uuidString)
            .execute()
    }

    func delete(id: UUID) async throws {
        try await client.schema("api").from("object")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }
}
