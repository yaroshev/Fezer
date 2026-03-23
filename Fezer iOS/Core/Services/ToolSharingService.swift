import Foundation
import Supabase

@MainActor
final class ToolSharingService: ObservableObject {
    static let shared = ToolSharingService()

    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    // MARK: - Resolve Scanned Tool (bypasses RLS)

    func resolveScannedTool(qrCode: String) async throws -> ResolvedScannedTool {
        let response = try await supabase.schema("api")
            .rpc("resolve_scanned_tool", params: ["p_qr_code": qrCode])
            .execute()

        return try JSONDecoder().decode(ResolvedScannedTool.self, from: response.data)
    }

    // MARK: - Share Tool (via RPC)

    func shareTool(
        toolId: UUID,
        userId: UUID,
        accessLevel: ToolAccessGrant.AccessLevel = .checkout,
        expiresInDays: Int? = nil
    ) async throws -> ShareToolResult {
        var params: [String: String] = [
            "p_tool_id": toolId.uuidString,
            "p_user_id": userId.uuidString,
            "p_access_level": accessLevel.rawValue
        ]
        if let days = expiresInDays {
            params["p_expires_in_days"] = String(days)
        }

        let response = try await supabase.schema("api")
            .rpc("share_tool", params: params)
            .execute()

        return try JSONDecoder().decode(ShareToolResult.self, from: response.data)
    }

    // MARK: - Fetch Grants

    func fetchGrantsForTool(_ toolId: UUID) async throws -> [ToolAccessGrant] {
        let response = try await supabase.schema("api")
            .from("tool_access_grants")
            .select()
            .eq("tool_id", value: toolId.uuidString)
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder().decode([ToolAccessGrantResponse].self, from: response.data)
            .compactMap { $0.toModel() }
    }

    func fetchMyGrants() async throws -> [ToolAccessGrant] {
        guard let userId = AuthManager.shared.currentUser?.id else { return [] }

        let response = try await supabase.schema("api")
            .from("tool_access_grants")
            .select()
            .eq("granted_to", value: userId.uuidString)
            .is("revoked_at", value: nil)
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder().decode([ToolAccessGrantResponse].self, from: response.data)
            .compactMap { $0.toModel() }
            .filter { $0.isActive }
    }

    // MARK: - Revoke

    func revokeGrant(_ id: UUID) async throws {
        let now = Formatters.iso8601.string(from: Date())
        _ = try await supabase.schema("api")
            .from("tool_access_grants")
            .update(["revoked_at": now])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func revokeAllGrants(for toolId: UUID) async throws {
        let now = Formatters.iso8601.string(from: Date())
        _ = try await supabase.schema("api")
            .from("tool_access_grants")
            .update(["revoked_at": now])
            .eq("tool_id", value: toolId.uuidString)
            .is("revoked_at", value: nil)
            .execute()
    }
}
