import Foundation
import Supabase

final class PositionService {
    static let shared = PositionService()
    private init() {}

    private let supabase = SupabaseService.shared.supabaseClient
    private let iso = ISO8601DateFormatter()

    // MARK: - Fetch

    func fetchPositions(companyId: UUID) async throws -> [Position] {
        let response: [PositionResponse] = try await supabase
            .schema("api")
            .from("positions")
            .select("id, company_id, parent_position_id, name, permissions, display_order, created_at, updated_at")
            .eq("company_id", value: companyId.uuidString)
            .order("display_order", ascending: true)
            .order("name", ascending: true)
            .execute()
            .value

        return response.compactMap { $0.toModel() }
    }

    // MARK: - Create

    func createPosition(
        companyId: UUID,
        name: String,
        parentPositionId: UUID? = nil,
        permissions: [String] = [],
        displayOrder: Int = 0
    ) async throws -> Position {
        let id = UUID()
        let now = iso.string(from: Date())
        let insert = PositionInsert(
            id: id.uuidString,
            company_id: companyId.uuidString,
            parent_position_id: parentPositionId?.uuidString,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            permissions: permissions,
            display_order: displayOrder,
            created_at: now,
            updated_at: now
        )
        _ = try await supabase.schema("api").from("positions").insert(insert).execute()
        return Position(
            id: id,
            companyId: companyId,
            parentPositionId: parentPositionId,
            name: insert.name,
            permissions: permissions,
            displayOrder: displayOrder,
            createdAt: iso.date(from: now) ?? Date(),
            updatedAt: iso.date(from: now) ?? Date()
        )
    }

    // MARK: - Update

    func updatePosition(_ position: Position) async throws {
        let update = PositionUpdate(
            parent_position_id: position.parentPositionId?.uuidString,
            name: position.name.trimmingCharacters(in: .whitespacesAndNewlines),
            permissions: position.permissions,
            display_order: position.displayOrder,
            updated_at: iso.string(from: Date())
        )
        _ = try await supabase
            .schema("api")
            .from("positions")
            .update(update)
            .eq("id", value: position.id.uuidString)
            .execute()
    }

    // MARK: - Delete

    func deletePosition(id: UUID) async throws {
        _ = try await supabase
            .schema("api")
            .from("positions")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    // MARK: - Hierarchy

    /// Returns positions organized as a tree. Root positions have no parent.
    func buildTree(from positions: [Position]) -> [PositionTreeNode] {
        let byId = Dictionary(uniqueKeysWithValues: positions.map { ($0.id, $0) })
        var children: [UUID: [Position]] = [:]
        for p in positions {
            let parentId = p.parentPositionId ?? UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
            if parentId.uuidString != "00000000-0000-0000-0000-000000000000" {
                children[p.parentPositionId!, default: []].append(p)
            }
        }
        for (k, _) in children {
            children[k]?.sort { $0.displayOrder < $1.displayOrder || ($0.displayOrder == $1.displayOrder && $0.name < $1.name) }
        }
        let roots = positions.filter { $0.parentPositionId == nil }
            .sorted { $0.displayOrder < $1.displayOrder || ($0.displayOrder == $1.displayOrder && $0.name < $1.name) }

        func node(for p: Position, depth: Int) -> PositionTreeNode {
            let childPositions = children[p.id] ?? []
            return PositionTreeNode(
                position: p,
                depth: depth,
                children: childPositions.map { node(for: $0, depth: depth + 1) }
            )
        }
        return roots.map { node(for: $0, depth: 0) }
    }

    /// Flatten tree for list display with indentation info.
    func flattenTree(_ nodes: [PositionTreeNode]) -> [PositionTreeNode] {
        var result: [PositionTreeNode] = []
        func visit(_ n: PositionTreeNode) {
            result.append(n)
            for c in n.children {
                visit(c)
            }
        }
        for n in nodes {
            visit(n)
        }
        return result
    }
}

/// Tree node for hierarchy display.
struct PositionTreeNode: Identifiable {
    let position: Position
    let depth: Int
    let children: [PositionTreeNode]

    var id: UUID { position.id }
}
