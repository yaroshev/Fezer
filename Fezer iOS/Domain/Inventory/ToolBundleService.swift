import Foundation

class ToolBundleService: ObservableObject {
    static let shared = ToolBundleService()

    private let store = Store.shared

    @Published var bundles: [Obj] = []
    @Published var isLoading = false

    private init() {}

    // MARK: - Fetch

    func fetchAll() async throws -> [Obj] {
        var result = try await store.objects(type: .bundle, excludeArchived: false, limit: 1000, offset: 0)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let counts = try await fetchToolCountsByBundle()
        for i in result.indices { result[i].meta["tool_count"] = .number(Double(counts[result[i].id, default: 0])) }
        return result
    }

    func fetch(byId bundleId: UUID) async throws -> Obj? {
        guard let obj = try await store.object(id: bundleId), obj.isBundle else { return nil }
        return obj
    }

    func fetch(byQRCode qrCode: String) async throws -> Obj? {
        try await store.object(qrCode: qrCode, type: .bundle)
    }

    func fetchTools(inBundle bundleId: UUID) async throws -> [Obj] {
        try await store.objectsVia(predicate: .containedIn, targetId: bundleId, type: .tool)
    }

    // MARK: - Mutate

    func create(name: String, icon: String? = nil, companyId: UUID? = nil, toolIds: [UUID] = []) async throws -> Obj {
        let userId = await currentUserId()
        let orgId = try await resolveOrgId(companyId: companyId)
        let obj = Obj.bundle(name: name, orgId: orgId, icon: icon, createdBy: userId)
        try await store.insert(obj)
        guard let created = try await store.object(id: obj.id) else { throw ToolBundleError.invalidData }
        if !toolIds.isEmpty { try await assignTools(toolIds, toBundleId: created.id) }
        return created
    }

    func update(_ obj: Obj) async throws -> Obj {
        try await store.update(obj)
        guard let updated = try await store.object(id: obj.id) else { throw ToolBundleError.invalidData }
        return updated
    }

    func delete(_ obj: Obj) async throws {
        try await removeAllTools(fromBundleId: obj.id)
        try await store.delete(objectId: obj.id)
    }

    // MARK: - Tool Assignment

    func assignTools(_ toolIds: [UUID], toBundleId bundleId: UUID) async throws {
        try await validateOwnershipCompatibility(toolIds: toolIds, forBundleId: bundleId)
        let bundle = try await fetch(byId: bundleId)
        let userId = await currentUserId()
        let orgId: UUID
        if let o = bundle?.orgId {
            orgId = o
        } else {
            orgId = try await store.ensurePersonalOrgId()
        }
        for toolId in toolIds {
            try await store.insert(
                RelationshipRecord(subjectId: toolId, predicate: .containedIn, targetId: bundleId, orgId: orgId, createdBy: userId)
            )
            if var tool = try await ToolService.shared.fetch(byId: toolId) {
                tool.bundleId = bundleId; tool.bundleName = bundle?.name
                _ = try? await ToolService.shared.update(tool)
            }
        }
    }

    func removeTools(_ toolIds: [UUID], fromBundleId bundleId: UUID) async throws {
        for toolId in toolIds {
            let edges = try await store.edges(subjectId: toolId, targetId: bundleId, predicate: .containedIn, activeOnly: true)
            for edge in edges { try await store.close(edge.id) }
            if var tool = try await ToolService.shared.fetch(byId: toolId) {
                tool.bundleId = nil; tool.bundleName = nil
                _ = try? await ToolService.shared.update(tool)
            }
        }
    }

    func removeAllTools(fromBundleId bundleId: UUID) async throws {
        let edges = try await store.edges(targetId: bundleId, predicate: .containedIn, activeOnly: true)
        for edge in edges { try await store.close(edge.id) }
    }

    @MainActor func refresh() async {
        isLoading = true; defer { isLoading = false }
        do {
            bundles = try await fetchAll()
        } catch {
            #if DEBUG
            print("[ToolBundleService] refresh failed: \(error.localizedDescription)")
            #endif
        }
    }

    // MARK: - Helpers

    private func currentUserId() async -> UUID { await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() } }

    private func resolveOrgId(companyId: UUID?) async throws -> UUID {
        if let companyId { return companyId }
        return try await store.ensurePersonalOrgId()
    }

    private func fetchToolCountsByBundle() async throws -> [UUID: Int] {
        let edges = try await store.edges(predicate: .containedIn, activeOnly: true)
        return edges.reduce(into: [:]) { $0[$1.targetId, default: 0] += 1 }
    }

    private func validateOwnershipCompatibility(toolIds: [UUID], forBundleId bundleId: UUID) async throws {
        guard !toolIds.isEmpty, let bundle = try await fetch(byId: bundleId) else { return }
        for toolId in toolIds {
            guard let tool = try await ToolService.shared.fetch(byId: toolId) else { continue }
            if tool.companyId != bundle.companyId { throw ToolBundleError.incompatibleOwnership }
        }
    }
}

enum ToolBundleError: LocalizedError {
    case invalidData, notFound, incompatibleOwnership
    var errorDescription: String? {
        switch self {
        case .invalidData: return "Invalid bundle data"
        case .notFound: return "Bundle not found"
        case .incompatibleOwnership: return "Tools can only be added to bundles with the same ownership scope"
        }
    }
}
