import Foundation
import Supabase

@MainActor
final class CompanyInvitationService: ObservableObject {
    static let shared = CompanyInvitationService()

    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    // MARK: - Create

    func createInvitation(
        companyId: UUID,
        inviteType: CompanyInvitation.InviteType,
        email: String? = nil,
        role: String = "member",
        teamId: UUID? = nil,
        maxUses: Int? = 1,
        expiresInDays: Int = 7
    ) async throws -> CompanyInvitation {
        guard let userId = AuthManager.shared.currentUser?.id else {
            throw InvitationError.notAuthenticated
        }

        let insert = CompanyInvitationInsert(
            companyId: companyId,
            invitedBy: userId,
            inviteType: inviteType,
            email: email,
            role: role,
            teamId: teamId,
            maxUses: maxUses,
            expiresInDays: expiresInDays
        )

        let response = try await supabase.schema("api")
            .from("company_invitations")
            .insert(insert)
            .select()
            .single()
            .execute()

        guard let invitation = try JSONDecoder().decode(CompanyInvitationResponse.self, from: response.data).toModel() else {
            throw InvitationError.invalidData
        }

        return invitation
    }

    // MARK: - Accept (via RPC)

    func acceptInvitation(token: String) async throws -> InvitationAcceptResult {
        let response = try await supabase.schema("api")
            .rpc("accept_company_invitation", params: ["p_token": token])
            .execute()

        return try JSONDecoder().decode(InvitationAcceptResult.self, from: response.data)
    }

    // MARK: - Fetch

    func fetchInvitations(for companyId: UUID) async throws -> [CompanyInvitation] {
        let response = try await supabase.schema("api")
            .from("company_invitations")
            .select()
            .eq("company_id", value: companyId.uuidString)
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder().decode([CompanyInvitationResponse].self, from: response.data)
            .compactMap { $0.toModel() }
    }

    func fetchActiveInvitations(for companyId: UUID) async throws -> [CompanyInvitation] {
        let all = try await fetchInvitations(for: companyId)
        return all.filter { $0.isActive }
    }

    // MARK: - Revoke

    func revokeInvitation(_ id: UUID) async throws {
        _ = try await supabase.schema("api")
            .from("company_invitations")
            .update(["status": "revoked"])
            .eq("id", value: id.uuidString)
            .execute()
    }

    // MARK: - Create Shareable Link

    func createShareableLink(
        companyId: UUID,
        role: String = "member",
        teamId: UUID? = nil,
        maxUses: Int? = nil
    ) async throws -> CompanyInvitation {
        try await createInvitation(
            companyId: companyId,
            inviteType: .link,
            role: role,
            teamId: teamId,
            maxUses: maxUses,
            expiresInDays: 30
        )
    }
}

// MARK: - Errors

enum InvitationError: LocalizedError {
    case notAuthenticated
    case invalidData
    case expired
    case alreadyMember
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "You must be signed in"
        case .invalidData:      return "Invalid invitation data"
        case .expired:          return "This invitation has expired"
        case .alreadyMember:    return "You are already a member"
        case .failed(let msg):  return msg
        }
    }
}
