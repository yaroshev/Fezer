import Foundation

struct RelationshipRepository {
    private let client = SupabaseService.shared.supabaseClient

    func list(
        subjectId: UUID? = nil,
        targetId: UUID? = nil,
        orgId: UUID? = nil,
        predicate: V2RelationshipType? = nil,
        activeOnly: Bool = true
    ) async throws -> [RelationshipRecord] {
        var query = client.schema("api").from("relationship").select(DB.edgeSelect)
        if let subjectId {
            query = query.eq("subject_id", value: subjectId.uuidString)
        }
        if let targetId {
            query = query.eq("target_id", value: targetId.uuidString)
        }
        if let orgId {
            query = query.eq("org_id", value: orgId.uuidString)
        }
        if let predicate {
            query = query.eq("predicate", value: predicate.rawValue)
        }
        if activeOnly {
            query = query.is("valid_until", value: nil)
        }

        let data = try await query.execute().data
        return try DB.decoder.decode([RelationshipRecord].self, from: data)
    }

    func insert(_ relationship: RelationshipRecord) async throws {
        struct Row: Encodable {
            let id: String
            let subject_id: String
            let predicate: String
            let target_id: String
            let org_id: String
            let created_by: String?
            let meta: [String: JSONValue]
        }

        try await client.schema("api").from("relationship")
            .insert(
                Row(
                    id: relationship.id.uuidString,
                    subject_id: relationship.subjectId.uuidString,
                    predicate: relationship.predicate,
                    target_id: relationship.targetId.uuidString,
                    org_id: relationship.orgId.uuidString,
                    created_by: relationship.createdBy?.uuidString,
                    meta: relationship.meta
                )
            )
            .execute()
    }

    func close(id: UUID, at date: Date = .now) async throws {
        struct Row: Encodable {
            let valid_until: String
        }

        try await client.schema("api").from("relationship")
            .update(Row(valid_until: Formatters.iso8601.string(from: date)))
            .eq("id", value: id.uuidString)
            .execute()
    }

    func updateMeta(id: UUID, meta: [String: JSONValue]) async throws {
        try await client.schema("api").from("relationship")
            .update(["meta": meta])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func closeActive(subjectId: UUID, predicate: V2RelationshipType, at date: Date = .now) async throws {
        struct Row: Encodable {
            let valid_until: String
        }

        try await client.schema("api").from("relationship")
            .update(Row(valid_until: Formatters.iso8601.string(from: date)))
            .eq("subject_id", value: subjectId.uuidString)
            .eq("predicate", value: predicate.rawValue)
            .is("valid_until", value: nil)
            .execute()
    }
}
