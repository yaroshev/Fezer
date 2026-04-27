import Foundation

struct ShareToolResult {
    let success: Bool
    let error: String?
    let grant_id: String?
    let tool_name: String?
    let expires_at: String?
}

@MainActor
final class ToolSharingService {
    static let shared = ToolSharingService()

    private init() {}

    // MARK: - Share Tool (client-side, replaces dropped RPC)

    func shareTool(
        toolId: UUID,
        userId: UUID,
        accessLevel: ToolAccessGrant.AccessLevel = .checkout,
        expiresInDays: Int? = nil
    ) async throws -> ShareToolResult {
        let tool = try await ToolService.shared.fetch(byId: toolId)
        guard let tool else {
            return ShareToolResult(success: false, error: "Tool not found", grant_id: nil, tool_name: nil, expires_at: nil)
        }

        let orgId = tool.orgId
        let grantId = UUID()
        let now = Date()
        let expiresAt = expiresInDays.map { Calendar.current.date(byAdding: .day, value: $0, to: now)! }
        let expiresAtText = expiresAt.map { Formatters.iso8601.string(from: $0) }
        let grantor = AuthManager.shared.currentUser?.id ?? UUID()
        let edge = RelationshipRecord(
            id: grantId,
            subjectId: toolId,
            predicate: .grantedAccess,
            targetId: userId,
            orgId: orgId,
            createdBy: grantor,
            validFrom: now,
            meta: .compact([
                "access_level": .string(accessLevel.rawValue),
                "expires_at": .from(expiresAtText)
            ])
        )
        try await Store.shared.insert(edge)

        return ShareToolResult(
            success: true,
            error: nil,
            grant_id: grantId.uuidString,
            tool_name: tool.name,
            expires_at: expiresAtText
        )
    }

    // MARK: - Fetch Grants (V2: api.relationship predicate='granted_access')

    func fetchGrantsForTool(_ toolId: UUID) async throws -> [ToolAccessGrant] {
        let edges = try await Store.shared.edges(
            subjectId: toolId,
            predicate: .grantedAccess,
            activeOnly: false
        )
        return edges
            .sorted { $0.createdAt > $1.createdAt }
            .compactMap(\.toToolAccessGrant)
    }

    func fetchMyGrants() async throws -> [ToolAccessGrant] {
        guard let userId = AuthManager.shared.currentUser?.id else { return [] }
        let edges = try await Store.shared.edges(
            targetId: userId,
            predicate: .grantedAccess,
            activeOnly: true
        )
        return edges
            .sorted { $0.createdAt > $1.createdAt }
            .compactMap(\.toToolAccessGrant)
            .filter { $0.isActive }
    }

    // MARK: - Revoke

    func revokeGrant(_ id: UUID) async throws {
        try await Store.shared.close(id)
    }

    func revokeAllGrants(for toolId: UUID) async throws {
        let edges = try await Store.shared.edges(
            subjectId: toolId,
            predicate: .grantedAccess,
            activeOnly: true
        )
        for edge in edges {
            try await Store.shared.close(edge.id)
        }
    }
}

private extension RelationshipRecord {
    var toToolAccessGrant: ToolAccessGrant? {
        let accessLevel = meta.string("access_level")
            .flatMap(ToolAccessGrant.AccessLevel.init(rawValue:)) ?? .checkout
        return ToolAccessGrant(
            id: id,
            toolId: subjectId,
            grantedTo: targetId,
            grantedBy: createdBy ?? UUID(),
            accessLevel: accessLevel,
            expiresAt: meta.date("expires_at"),
            revokedAt: validUntil,
            createdAt: createdAt
        )
    }
}
