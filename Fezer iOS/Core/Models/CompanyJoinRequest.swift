import Foundation

// MARK: - Company Join Request

struct CompanyJoinRequest: Identifiable {
    let id: UUID
    let companyId: UUID
    let userId: UUID
    let message: String?
    let source: JoinSource
    let sourceToolId: UUID?
    var status: JoinRequestStatus
    let assignedRole: String
    let assignedTeamId: UUID?
    let reviewedBy: UUID?
    let reviewedAt: Date?
    let createdAt: Date

    var userName: String?
    var userEmail: String?
    var companyName: String?

    enum JoinSource: String, Codable {
        case manual, qrScan = "qr_scan", invitationLink = "invitation_link"

        var displayName: String {
            switch self {
            case .manual:         return "Manual Request"
            case .qrScan:         return "QR Code Scan"
            case .invitationLink: return "Invitation Link"
            }
        }

        var icon: String {
            switch self {
            case .manual:         return "person.badge.plus"
            case .qrScan:         return "qrcode.viewfinder"
            case .invitationLink: return "link"
            }
        }
    }

    enum JoinRequestStatus: String, Codable, CaseIterable {
        case pending, approved, denied

        var displayName: String {
            switch self {
            case .pending:  return "Pending"
            case .approved: return "Approved"
            case .denied:   return "Denied"
            }
        }

        var icon: String {
            switch self {
            case .pending:  return "clock.fill"
            case .approved: return "checkmark.circle.fill"
            case .denied:   return "xmark.circle.fill"
            }
        }
    }
}

// MARK: - Supabase Response

struct CompanyJoinRequestResponse: Codable {
    let id: String
    let company_id: String
    let user_id: String
    let message: String?
    let source: String
    let source_tool_id: String?
    let status: String
    let assigned_role: String
    let assigned_team_id: String?
    let reviewed_by: String?
    let reviewed_at: String?
    let created_at: String
    let users: UserRef?
    let companies: CompanyRef?

    struct UserRef: Codable {
        let first_name: String?
        let last_name: String?
        let email: String?
    }

    struct CompanyRef: Codable {
        let name: String?
    }

    func toModel() -> CompanyJoinRequest? {
        guard let id = UUID(uuidString: id),
              let companyId = UUID(uuidString: company_id),
              let userId = UUID(uuidString: user_id),
              let source = CompanyJoinRequest.JoinSource(rawValue: source),
              let status = CompanyJoinRequest.JoinRequestStatus(rawValue: status) else {
            return nil
        }

        return CompanyJoinRequest(
            id: id,
            companyId: companyId,
            userId: userId,
            message: message,
            source: source,
            sourceToolId: source_tool_id.flatMap(UUID.init(uuidString:)),
            status: status,
            assignedRole: assigned_role,
            assignedTeamId: assigned_team_id.flatMap(UUID.init(uuidString:)),
            reviewedBy: reviewed_by.flatMap(UUID.init(uuidString:)),
            reviewedAt: reviewed_at.flatMap { Formatters.parseISO8601($0) },
            createdAt: Formatters.parseISO8601(created_at),
            userName: [users?.first_name, users?.last_name].compactMap { $0 }.joined(separator: " "),
            userEmail: users?.email,
            companyName: companies?.name
        )
    }
}

// MARK: - Supabase Insert

struct CompanyJoinRequestInsert: Encodable {
    let company_id: String
    let user_id: String
    let message: String?
    let source: String
    let source_tool_id: String?

    init(companyId: UUID, userId: UUID, message: String? = nil, source: CompanyJoinRequest.JoinSource = .manual, sourceToolId: UUID? = nil) {
        self.company_id = companyId.uuidString
        self.user_id = userId.uuidString
        self.message = message
        self.source = source.rawValue
        self.source_tool_id = sourceToolId?.uuidString
    }
}

// MARK: - Approve Result

struct JoinRequestResult: Codable {
    let success: Bool
    let error: String?
    let user_id: String?
    let company_id: String?
    let role: String?
    let team_id: String?
}
