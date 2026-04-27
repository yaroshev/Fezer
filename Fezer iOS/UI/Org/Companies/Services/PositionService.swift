import Foundation

@MainActor
final class PositionService {
    static let shared = PositionService()
    private init() {}

    func fetchPositions(companyId: UUID) async throws -> [Position] {
        // Must scope by org: a global `object` list is capped and ordered by `created_at`, so parents
        // can fall outside the window while children remain — then `buildTree` never reaches them.
        let positions = try await Store.shared.objects(
            inOrgId: companyId,
            type: .position,
            excludeArchived: false,
            limit: 5000
        )
            .sorted { $0.createdAt < $1.createdAt }
        return positions.compactMap { $0.toPosition() }
    }

    func createPosition(
        companyId: UUID,
        name: String,
        parentPositionId: UUID?,
        permissions: [String],
        displayOrder: Int
    ) async throws -> Position {
        let obj = Obj(
            orgId: companyId,
            type: .position,
            name: name,
            meta: [
                "parent_position_id": parentPositionId.map { .string($0.uuidString) } ?? .null,
                "permissions": .array(permissions.map { .string($0) }),
                "display_order": .number(Double(displayOrder))
            ],
            createdBy: AuthManager.shared.currentUser?.id
        )
        try await Store.shared.insert(obj)
        return Position(
            id: obj.id, name: name, companyId: companyId,
            parentPositionId: parentPositionId,
            permissions: permissions, displayOrder: displayOrder,
            createdAt: obj.createdAt, updatedAt: obj.updatedAt
        )
    }

    func updatePosition(_ position: Position) async throws {
        let obj = Obj.from(position)
        try await Store.shared.update(obj)
    }

    func deletePosition(id: UUID) async throws {
        try await Store.shared.delete(objectId: id)
    }

    func buildTree(from positions: [Position]) -> [PositionTreeNode] {
        let ids = Set(positions.map(\.id))
        // If `parent_id` points at a row we did not load (deleted, wrong org, etc.), treat as root
        // so the row is still visible instead of vanishing from the hierarchy walk.
        let byParent = Dictionary(grouping: positions) { pos -> UUID? in
            guard let parentId = pos.parentPositionId else { return nil }
            return ids.contains(parentId) ? parentId : nil
        }

        func children(of parentId: UUID?, depth: Int) -> [PositionTreeNode] {
            (byParent[parentId] ?? [])
                .sorted { $0.displayOrder < $1.displayOrder }
                .map { pos in
                    PositionTreeNode(
                        id: pos.id, position: pos, depth: depth,
                        children: children(of: pos.id, depth: depth + 1)
                    )
                }
        }

        return children(of: nil, depth: 0)
    }

    func flattenTree(_ nodes: [PositionTreeNode]) -> [PositionTreeNode] {
        nodes.flatMap { [$0] + flattenTree($0.children) }
    }
}
