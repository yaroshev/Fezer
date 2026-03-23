import Foundation

// MARK: - Tool Access Grant

struct ToolAccessGrant: Identifiable {
    let id: UUID
    let toolId: UUID
    let grantedTo: UUID
    let grantedBy: UUID
    let accessLevel: AccessLevel
    let expiresAt: Date?
    let revokedAt: Date?
    let createdAt: Date

    var toolName: String?
    var grantedToName: String?
    var grantedByName: String?

    enum AccessLevel: String, Codable, CaseIterable, Identifiable {
        case view, checkout, manage

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .view:     return "View Only"
            case .checkout: return "Can Check Out"
            case .manage:   return "Full Access"
            }
        }

        var subtitle: String {
            switch self {
            case .view:     return "See tool details and status"
            case .checkout: return "Check out, return, and view"
            case .manage:   return "Edit, share, and full control"
            }
        }

        var icon: String {
            switch self {
            case .view:     return "eye.fill"
            case .checkout: return "arrow.up.and.down.circle.fill"
            case .manage:   return "gearshape.fill"
            }
        }

        var rank: Int {
            switch self {
            case .view:     return 1
            case .checkout: return 2
            case .manage:   return 3
            }
        }
    }

    var isActive: Bool {
        revokedAt == nil && (expiresAt == nil || expiresAt! > Date())
    }

    var isExpired: Bool {
        if let exp = expiresAt { return exp <= Date() }
        return false
    }

    var isRevoked: Bool { revokedAt != nil }
}

// MARK: - Supabase Response

struct ToolAccessGrantResponse: Codable {
    let id: String
    let tool_id: String
    let granted_to: String
    let granted_by: String
    let access_level: String
    let expires_at: String?
    let revoked_at: String?
    let created_at: String

    func toModel() -> ToolAccessGrant? {
        guard let id = UUID(uuidString: id),
              let toolId = UUID(uuidString: tool_id),
              let grantedTo = UUID(uuidString: granted_to),
              let grantedBy = UUID(uuidString: granted_by),
              let accessLevel = ToolAccessGrant.AccessLevel(rawValue: access_level) else {
            return nil
        }

        return ToolAccessGrant(
            id: id,
            toolId: toolId,
            grantedTo: grantedTo,
            grantedBy: grantedBy,
            accessLevel: accessLevel,
            expiresAt: expires_at.flatMap { Formatters.parseISO8601($0) },
            revokedAt: revoked_at.flatMap { Formatters.parseISO8601($0) },
            createdAt: Formatters.parseISO8601(created_at)
        )
    }
}

// MARK: - Share Tool Result

struct ShareToolResult: Codable {
    let success: Bool
    let error: String?
    let grant_id: String?
    let tool_name: String?
    let expires_at: String?
}

// MARK: - Resolved Scanned Tool

struct ResolvedScannedTool: Codable {
    let found: Bool
    let tool_id: String?
    let tool_name: String?
    let tool_status: String?
    let image_url: String?
    let company_id: String?
    let company_name: String?
    let is_personal: Bool?
    let has_access: Bool?
    let is_company_member: Bool?
    let pending_join_request: Bool?
    let assigned_to: String?
    let assigned_to_name: String?
    let qr_code: String?

    var toolUUID: UUID? { tool_id.flatMap(UUID.init(uuidString:)) }
    var companyUUID: UUID? { company_id.flatMap(UUID.init(uuidString:)) }
    var assignedToUUID: UUID? { assigned_to.flatMap(UUID.init(uuidString:)) }
    var itemStatus: ItemStatus? { tool_status.flatMap(ItemStatus.init(rawValue:)) }
}
