import Foundation

struct LocationRepository {
    private let client = SupabaseService.shared.supabaseClient

    func list(objectId: UUID, limit: Int = 50) async throws -> [LocationRecord] {
        let data = try await client.schema("api").from("location")
            .select(DB.locSelect)
            .eq("object_id", value: objectId.uuidString)
            .order("recorded_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([LocationRecord].self, from: data)
    }

    /// Latest **physical** placement (excludes `planned` rows).
    func current(objectId: UUID) async throws -> LocationRecord? {
        let data = try await client.schema("api").from("location")
            .select(DB.locSelect)
            .eq("object_id", value: objectId.uuidString)
            .neq("source", value: V2LocationSource.planned.rawValue)
            .order("recorded_at", ascending: false)
            .limit(1)
            .execute()
            .data
        return try DB.decoder.decode([LocationRecord].self, from: data).first
    }

    /// Latest intended / planned placement only.
    func latestPlanned(objectId: UUID) async throws -> LocationRecord? {
        let data = try await client.schema("api").from("location")
            .select(DB.locSelect)
            .eq("object_id", value: objectId.uuidString)
            .eq("source", value: V2LocationSource.planned.rawValue)
            .order("recorded_at", ascending: false)
            .limit(1)
            .execute()
            .data
        return try DB.decoder.decode([LocationRecord].self, from: data).first
    }

    func insert(_ location: LocationRecord) async throws {
        struct Row: Encodable {
            let id: String
            let object_id: String
            let org_id: String
            let lat: Double?
            let lng: Double?
            let label: String?
            let site_id: String?
            let source: String
            let recorded_by: String?
        }

        try await client.schema("api").from("location")
            .insert(
                Row(
                    id: location.id.uuidString,
                    object_id: location.objectId.uuidString,
                    org_id: location.orgId.uuidString,
                    lat: location.lat,
                    lng: location.lng,
                    label: location.label,
                    site_id: location.siteId?.uuidString,
                    source: location.source,
                    recorded_by: location.recordedBy?.uuidString
                )
            )
            .execute()
    }
}
