import Foundation

// MARK: - Company Invitation

struct CompanyInvitation: Identifiable {
    let id: UUID
    let companyId: UUID
    let invitedBy: UUID
    let inviteType: InviteType
    let email: String?
    let token: String
    let role: String
    let teamId: UUID?
    let maxUses: Int?
    let useCount: Int
    let status: InvitationStatus
    let expiresAt: Date
    let acceptedBy: UUID?
    let acceptedAt: Date?
    let createdAt: Date

    enum InviteType: String, Codable, CaseIterable {
        case email, link, qr

        var displayName: String {
            switch self {
            case .email: return "Email"
            case .link:  return "Link"
            case .qr:    return "QR Code"
            }
        }

        var icon: String {
            switch self {
            case .email: return "envelope.fill"
            case .link:  return "link"
            case .qr:    return "qrcode"
            }
        }
    }

    enum InvitationStatus: String, Codable, CaseIterable {
        case pending, accepted, expired, revoked

        var displayName: String {
            switch self {
            case .pending:  return "Pending"
            case .accepted: return "Accepted"
            case .expired:  return "Expired"
            case .revoked:  return "Revoked"
            }
        }
    }

    var isActive: Bool {
        status == .pending && expiresAt > Date() && (maxUses == nil || useCount < maxUses!)
    }

    var shareURL: URL {
        var components = URLComponents(string: "https://fezer.app")!
        components.path = "/join/\(token)"
        return components.url!
    }

    var deepLinkURL: URL {
        URL(string: "me.fezer://join/\(token)")!
    }
}

// MARK: - Supabase Response

struct CompanyInvitationResponse: Codable {
    let id: String
    let company_id: String
    let invited_by: String
    let invite_type: String
    let email: String?
    let token: String
    let role: String
    let team_id: String?
    let max_uses: Int?
    let use_count: Int
    let status: String
    let expires_at: String
    let accepted_by: String?
    let accepted_at: String?
    let created_at: String

    func toModel() -> CompanyInvitation? {
        guard let id = UUID(uuidString: id),
              let companyId = UUID(uuidString: company_id),
              let invitedBy = UUID(uuidString: invited_by),
              let inviteType = CompanyInvitation.InviteType(rawValue: invite_type),
              let status = CompanyInvitation.InvitationStatus(rawValue: status) else {
            return nil
        }

        return CompanyInvitation(
            id: id,
            companyId: companyId,
            invitedBy: invitedBy,
            inviteType: inviteType,
            email: email,
            token: token,
            role: role,
            teamId: team_id.flatMap(UUID.init(uuidString:)),
            maxUses: max_uses,
            useCount: use_count,
            status: status,
            expiresAt: Formatters.parseISO8601(expires_at),
            acceptedBy: accepted_by.flatMap(UUID.init(uuidString:)),
            acceptedAt: accepted_at.flatMap { Formatters.parseISO8601($0) },
            createdAt: Formatters.parseISO8601(created_at)
        )
    }
}

// MARK: - Supabase Insert

struct CompanyInvitationInsert: Encodable {
    let company_id: String
    let invited_by: String
    let invite_type: String
    let email: String?
    let role: String
    let team_id: String?
    let max_uses: Int?
    let expires_at: String?

    init(
        companyId: UUID,
        invitedBy: UUID,
        inviteType: CompanyInvitation.InviteType,
        email: String? = nil,
        role: String = "member",
        teamId: UUID? = nil,
        maxUses: Int? = 1,
        expiresInDays: Int = 7
    ) {
        self.company_id = companyId.uuidString
        self.invited_by = invitedBy.uuidString
        self.invite_type = inviteType.rawValue
        self.email = email
        self.role = role
        self.team_id = teamId?.uuidString
        self.max_uses = maxUses
        self.expires_at = Formatters.iso8601.string(from: Date().addingTimeInterval(TimeInterval(expiresInDays * 86400)))
    }
}

// MARK: - Invitation Accept Result

struct InvitationAcceptResult: Codable {
    let success: Bool
    let error: String?
    let company_id: String?
    let company_name: String?
    let team_id: String?
    let team_name: String?
    let role: String?
}
