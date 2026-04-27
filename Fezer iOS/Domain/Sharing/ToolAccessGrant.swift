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

// V2: Access grants are stored as api.relationship (predicate='granted_access').
// DTOs are handled internally by ToolSharingService.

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

    init(from qr: Store.ResolvedQR) {
        self.found = true
        self.tool_id = qr.object_id.uuidString
        self.tool_name = qr.object_name
        self.tool_status = qr.object_status
        self.image_url = qr.image_url
        self.company_id = qr.org_id.uuidString
        self.company_name = qr.org_name
        self.is_personal = qr.org_slug.hasPrefix("personal-")
        self.has_access = qr.is_member
        self.is_company_member = qr.is_member
        self.pending_join_request = qr.has_pending
        self.assigned_to = nil
        self.assigned_to_name = nil
        self.qr_code = nil
    }
}
