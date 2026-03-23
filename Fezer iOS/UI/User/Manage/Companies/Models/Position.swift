import Foundation

/// Company position: defines hierarchy and permissions.
/// Assigned to members via company_members.position_id.
struct Position: Identifiable, Codable, Hashable {
    let id: UUID
    let companyId: UUID
    var parentPositionId: UUID?
    var name: String
    var permissions: [String]
    var displayOrder: Int
    let createdAt: Date
    var updatedAt: Date

    /// Permissions as Set<Permission> for permission checks.
    var permissionSet: Set<Permission> {
        Set(permissions.compactMap { Permission(rawValue: $0) })
    }
}

// MARK: - API Responses

struct PositionResponse: Codable {
    let id: String
    let company_id: String
    let parent_position_id: String?
    let name: String
    let permissions: [String]
    let display_order: Int
    let created_at: String
    let updated_at: String

    func toModel() -> Position? {
        guard let id = UUID(uuidString: id),
              let companyId = UUID(uuidString: company_id) else { return nil }
        let parentId = parent_position_id.flatMap { UUID(uuidString: $0) }
        let createdAt = Formatters.parseISO8601(created_at)
        let updatedAt = Formatters.parseISO8601(updated_at)
        return Position(
            id: id,
            companyId: companyId,
            parentPositionId: parentId,
            name: name,
            permissions: permissions,
            displayOrder: display_order,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

struct PositionInsert: Encodable {
    let id: String
    let company_id: String
    let parent_position_id: String?
    let name: String
    let permissions: [String]
    let display_order: Int
    let created_at: String
    let updated_at: String
}

struct PositionUpdate: Encodable {
    let parent_position_id: String?
    let name: String
    let permissions: [String]
    let display_order: Int
    let updated_at: String
}
