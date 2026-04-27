import Foundation

struct ResolveQRRow: Decodable, Sendable {
    let object_id: UUID
    let object_name: String
    let object_type: String
    let object_status: String
    let image_url: String?
    let org_id: UUID
    let org_name: String
    let org_slug: String
    let is_member: Bool
    let has_pending: Bool
}

struct PendingAccessRequestRow: Decodable, Identifiable, Sendable {
    let id: UUID
    let object_id: UUID
    let org_id: UUID
    let actor_id: UUID
    let payload: Payload
    let occurred_at: Date

    struct Payload: Decodable, Sendable {
        let status: String?
        let message: String?
    }

    var isPending: Bool { payload.status == "pending" }
}

struct AccessRepository {
    private let client = SupabaseService.shared.supabaseClient

    func resolveQR(_ qrCode: String) async throws -> ResolveQRRow? {
        let data = try await client.schema("api")
            .rpc("resolve_qr", params: ["p_qr_code": qrCode])
            .execute()
            .data
        return try DB.decoder.decode([ResolveQRRow].self, from: data).first
    }

    func requestAccess(objectId: UUID, message: String? = nil) async throws -> UUID? {
        struct Params: Encodable {
            let p_object_id: String
            let p_message: String?
        }
        let data = try await client.schema("api")
            .rpc(
                "request_access",
                params: Params(p_object_id: objectId.uuidString, p_message: message)
            )
            .execute()
            .data
        // PostgREST returns scalar `uuid` JSON-encoded (or `null`), not `{ "request_access": ... }`.
        return try decodeRPCOptionalUUID(data)
    }

    /// v2: ask to join an org from discovery (profile / search). Server RPC mirrors `request_access` semantics for the org.
    func requestOrgMembership(orgId: UUID, message: String? = nil) async throws -> UUID? {
        struct Params: Encodable {
            let p_org_id: String
            let p_message: String?
        }
        let data = try await client.schema("api")
            .rpc(
                "request_org_membership",
                params: Params(p_org_id: orgId.uuidString, p_message: message)
            )
            .execute()
            .data
        return try decodeRPCOptionalUUID(data)
    }

    func fetchPendingAccessRequests(orgId: UUID) async throws -> [PendingAccessRequestRow] {
        let data = try await client.schema("api").from("event")
            .select("id, object_id, org_id, actor_id, payload, occurred_at")
            .eq("org_id", value: orgId.uuidString)
            .eq("type", value: V2EventType.accessRequest.rawValue)
            .order("occurred_at", ascending: false)
            .execute()
            .data
        return try DB.decoder.decode([PendingAccessRequestRow].self, from: data)
            .filter(\.isPending)
    }

    func respondAccessRequest(eventId: UUID, approved: Bool, role: OrgRole = .member) async throws -> Bool {
        struct Params: Encodable {
            let p_event_id: String
            let p_approved: Bool
            let p_role: String
        }
        let data = try await client.schema("api")
            .rpc(
                "respond_access_request",
                params: Params(
                    p_event_id: eventId.uuidString,
                    p_approved: approved,
                    p_role: role.rawValue
                )
            )
            .execute()
            .data
        return try decodeRPCBool(data)
    }

    /// Scalar `uuid` / `null` from `api.request_access`, with legacy wrapped shape if ever used.
    private func decodeRPCOptionalUUID(_ data: Data) throws -> UUID? {
        if data.isEmpty { return nil }
        do {
            return try DB.decoder.decode(UUID?.self, from: data)
        } catch {
            struct Legacy: Decodable {
                let request_access: String?
            }
            if let legacy = try? DB.decoder.decode(Legacy.self, from: data) {
                return legacy.request_access.flatMap { UUID(uuidString: $0) }
            }
            struct LegacyOrg: Decodable {
                let request_org_membership: String?
            }
            if let legacy = try? DB.decoder.decode(LegacyOrg.self, from: data) {
                return legacy.request_org_membership.flatMap { UUID(uuidString: $0) }
            }
            throw error
        }
    }

    /// Scalar `boolean` from `api.respond_access_request`.
    private func decodeRPCBool(_ data: Data) throws -> Bool {
        do {
            return try DB.decoder.decode(Bool.self, from: data)
        } catch {
            struct Legacy: Decodable {
                let respond_access_request: Bool
            }
            return try DB.decoder.decode(Legacy.self, from: data).respond_access_request
        }
    }
}
