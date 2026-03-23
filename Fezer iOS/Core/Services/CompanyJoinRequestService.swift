import Foundation
import Supabase

@MainActor
final class CompanyJoinRequestService: ObservableObject {
    static let shared = CompanyJoinRequestService()

    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    private static let selectQuery = """
        id, company_id, user_id, message, source, source_tool_id, status,
        assigned_role, assigned_team_id, reviewed_by, reviewed_at, created_at,
        users:user_id (first_name, last_name, email),
        companies:company_id (name)
    """

    // MARK: - Create

    func createJoinRequest(
        companyId: UUID,
        message: String? = nil,
        source: CompanyJoinRequest.JoinSource = .manual,
        sourceToolId: UUID? = nil
    ) async throws -> CompanyJoinRequest {
        guard let userId = AuthManager.shared.currentUser?.id else {
            throw JoinRequestError.notAuthenticated
        }

        let insert = CompanyJoinRequestInsert(
            companyId: companyId,
            userId: userId,
            message: message,
            source: source,
            sourceToolId: sourceToolId
        )

        let response = try await supabase.schema("api")
            .from("company_join_requests")
            .insert(insert)
            .select(Self.selectQuery)
            .single()
            .execute()

        guard let request = try JSONDecoder().decode(CompanyJoinRequestResponse.self, from: response.data).toModel() else {
            throw JoinRequestError.invalidData
        }

        // Notify company admins
        try await notifyCompanyAdmins(companyId: companyId, request: request)

        return request
    }

    // MARK: - Approve / Deny (via RPC)

    func approve(requestId: UUID, role: String = "member", teamId: UUID? = nil) async throws -> JoinRequestResult {
        var params: [String: String] = ["p_request_id": requestId.uuidString, "p_role": role]
        if let teamId = teamId {
            params["p_team_id"] = teamId.uuidString
        }

        let response = try await supabase.schema("api")
            .rpc("approve_join_request", params: params)
            .execute()

        let result = try JSONDecoder().decode(JoinRequestResult.self, from: response.data)

        if result.success {
            await PermissionEngine.shared.load()
        }

        return result
    }

    func deny(requestId: UUID, reason: String? = nil) async throws -> JoinRequestResult {
        var params: [String: String] = ["p_request_id": requestId.uuidString]
        if let reason = reason {
            params["p_reason"] = reason
        }

        let response = try await supabase.schema("api")
            .rpc("deny_join_request", params: params)
            .execute()

        return try JSONDecoder().decode(JoinRequestResult.self, from: response.data)
    }

    // MARK: - Fetch

    func fetchPendingRequests(for companyId: UUID) async throws -> [CompanyJoinRequest] {
        let response = try await supabase.schema("api")
            .from("company_join_requests")
            .select(Self.selectQuery)
            .eq("company_id", value: companyId.uuidString)
            .eq("status", value: "pending")
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder().decode([CompanyJoinRequestResponse].self, from: response.data)
            .compactMap { $0.toModel() }
    }

    func fetchMyRequests() async throws -> [CompanyJoinRequest] {
        guard let userId = AuthManager.shared.currentUser?.id else { return [] }

        let response = try await supabase.schema("api")
            .from("company_join_requests")
            .select(Self.selectQuery)
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder().decode([CompanyJoinRequestResponse].self, from: response.data)
            .compactMap { $0.toModel() }
    }

    func hasPendingRequest(for companyId: UUID) async throws -> Bool {
        guard let userId = AuthManager.shared.currentUser?.id else { return false }

        let response = try await supabase.schema("api")
            .from("company_join_requests")
            .select("id", head: true, count: .exact)
            .eq("company_id", value: companyId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .eq("status", value: "pending")
            .execute()

        return (response.count ?? 0) > 0
    }

    // MARK: - Cancel

    func cancelRequest(_ id: UUID) async throws {
        _ = try await supabase.schema("api")
            .from("company_join_requests")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    // MARK: - Private

    private func notifyCompanyAdmins(companyId: UUID, request: CompanyJoinRequest) async throws {
        let membersResponse = try await supabase.schema("api")
            .from("company_members")
            .select("user_id, role")
            .eq("company_id", value: companyId.uuidString)
            .in("role", values: ["owner", "admin"])
            .execute()

        struct MemberRow: Codable { let user_id: String; let role: String }
        let admins = try JSONDecoder().decode([MemberRow].self, from: membersResponse.data)

        let requesterName = request.userName ?? "Someone"
        let companyName = request.companyName ?? "your company"

        for admin in admins {
            let notification = Notification(
                userId: UUID(uuidString: admin.user_id) ?? UUID(),
                title: "Join Request",
                message: "\(requesterName) wants to join \(companyName)",
                type: .joinRequestReceived,
                relatedId: request.id.uuidString
            )
            _ = try? await NotificationService.shared.createNotification(notification)
        }
    }
}

// MARK: - Errors

enum JoinRequestError: LocalizedError {
    case notAuthenticated
    case invalidData
    case alreadyRequested
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "You must be signed in"
        case .invalidData:      return "Invalid request data"
        case .alreadyRequested: return "You already have a pending request"
        case .failed(let msg):  return msg
        }
    }
}
