import Foundation

struct Position: Identifiable, Hashable {
    let id: UUID
    var name: String
    let companyId: UUID
    var parentPositionId: UUID?
    var permissions: [String]
    var displayOrder: Int
    let createdAt: Date
    var updatedAt: Date
}

struct PositionTreeNode: Identifiable {
    let id: UUID
    let position: Position
    let depth: Int
    var children: [PositionTreeNode]
}

// MARK: - ObjectRecord Bridge

extension ObjectRecord {
    func toPosition() -> Position? {
        guard type == ObjectRecord.typePosition else { return nil }
        return Position(
            id: id, name: name, companyId: orgId,
            parentPositionId: meta["parent_position_id"]?.uuidValue,
            permissions: meta["permissions"]?.stringArray ?? [],
            displayOrder: meta["display_order"]?.intValue ?? 0,
            createdAt: createdAt, updatedAt: updatedAt
        )
    }

    static func from(_ position: Position) -> ObjectRecord {
        ObjectRecord(
            id: position.id, orgId: position.companyId,
            type: ObjectRecord.typePosition, name: position.name,
            status: "active",
            meta: [
                "parent_position_id": position.parentPositionId.map { .string($0.uuidString) } ?? .null,
                "permissions": .array(position.permissions.map { .string($0) }),
                "display_order": .from(position.displayOrder)
            ],
            createdBy: nil,
            createdAt: position.createdAt, updatedAt: position.updatedAt
        )
    }
}
