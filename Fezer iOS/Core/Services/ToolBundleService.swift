import Foundation

// MARK: - Tool Bundle Service

class ToolBundleService: ObservableObject {
    static let shared = ToolBundleService()

    private let supabase = SupabaseService.shared.supabaseClient

    @Published var bundles: [ToolBundle] = []
    @Published var isLoading = false

    private init() {}

    private static let selectQuery = """
        id, created_by, company_id, name, qr_code, icon, created_at, updated_at
    """

    // MARK: - Fetch

    func fetchAll() async throws -> [ToolBundle] {
        async let bundlesResponse = supabase.schema("api").from("tool_bundles")
            .select(Self.selectQuery)
            .order("name", ascending: true)
            .execute()
        async let countsByBundle = fetchAccessibleToolCountsByBundle()

        let response = try await bundlesResponse
        let counts = try await countsByBundle

        return try JSONDecoder().decode([ToolBundleResponse].self, from: response.data)
            .compactMap { $0.toToolBundle() }
            .map { bundle in
                var updated = bundle
                updated.toolCount = counts[bundle.id, default: 0]
                return updated
            }
    }

    func fetch(byId bundleId: UUID) async throws -> ToolBundle? {
        let response = try await supabase.schema("api").from("tool_bundles")
            .select(Self.selectQuery)
            .eq("id", value: bundleId.uuidString)
            .single()
            .execute()
        return try? JSONDecoder().decode(ToolBundleResponse.self, from: response.data).toToolBundle()
    }

    func fetch(byQRCode qrCode: String) async throws -> ToolBundle? {
        let response = try await supabase.schema("api").from("tool_bundles")
            .select(Self.selectQuery)
            .eq("qr_code", value: qrCode)
            .single()
            .execute()
        return try? JSONDecoder().decode(ToolBundleResponse.self, from: response.data).toToolBundle()
    }

    func fetchTools(inBundle bundleId: UUID) async throws -> [Tool] {
        let response = try await supabase.schema("api").from("tools")
            .select(ToolService.publicSelectQuery)
            .eq("bundle_id", value: bundleId.uuidString)
            .order("name", ascending: true)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .compactMap { $0.toTool() }
    }

    // MARK: - Mutate

    func create(name: String, icon: String? = nil, companyId: UUID? = nil, toolIds: [UUID] = []) async throws -> ToolBundle {
        let userId = await currentUserId()
        let bundle = ToolBundle(name: name, icon: icon, createdBy: userId, companyId: companyId)
        let response = try await supabase.schema("api").from("tool_bundles")
            .insert(ToolBundleInsert(from: bundle))
            .select(Self.selectQuery)
            .single()
            .execute()
        guard let created = try JSONDecoder().decode(ToolBundleResponse.self, from: response.data).toToolBundle() else {
            throw ToolBundleError.invalidData
        }
        if !toolIds.isEmpty {
            try await assignTools(toolIds, toBundleId: created.id)
        }
        return created
    }

    func update(_ bundle: ToolBundle) async throws -> ToolBundle {
        let response = try await supabase.schema("api").from("tool_bundles")
            .update(ToolBundleUpdate(name: bundle.name, icon: bundle.icon, companyId: bundle.companyId))
            .eq("id", value: bundle.id.uuidString)
            .select(Self.selectQuery)
            .single()
            .execute()
        guard let updated = try JSONDecoder().decode(ToolBundleResponse.self, from: response.data).toToolBundle() else {
            throw ToolBundleError.invalidData
        }
        return updated
    }

    func delete(_ bundle: ToolBundle) async throws {
        try await removeAllTools(fromBundleId: bundle.id)
        _ = try await supabase.schema("api").from("tool_bundles")
            .delete()
            .eq("id", value: bundle.id.uuidString)
            .execute()
    }

    // MARK: - Tool Assignment

    func assignTools(_ toolIds: [UUID], toBundleId bundleId: UUID) async throws {
        try await validateOwnershipCompatibility(toolIds: toolIds, forBundleId: bundleId)
        for toolId in toolIds {
            let update = ToolUpdate(bundleId: bundleId)
            _ = try await supabase.schema("api").from("tools")
                .update(update)
                .eq("id", value: toolId.uuidString)
                .execute()
        }
    }

    func removeTools(_ toolIds: [UUID], fromBundleId bundleId: UUID) async throws {
        for toolId in toolIds {
            let update = ToolUpdate(encodeBundleIdAsNull: true)
            _ = try await supabase.schema("api").from("tools")
                .update(update)
                .eq("id", value: toolId.uuidString)
                .eq("bundle_id", value: bundleId.uuidString)
                .execute()
        }
    }

    func removeAllTools(fromBundleId bundleId: UUID) async throws {
        let update = ToolUpdate(encodeBundleIdAsNull: true)
        _ = try await supabase.schema("api").from("tools")
            .update(update)
            .eq("bundle_id", value: bundleId.uuidString)
            .execute()
    }

    // MARK: - Convenience

    @MainActor
    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            bundles = try await fetchAll()
        } catch {
            // Silently fail; callers can retry.
        }
    }

    // MARK: - Helpers

    private func currentUserId() async -> UUID {
        await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() }
    }

    private func fetchAccessibleToolCountsByBundle() async throws -> [UUID: Int] {
        let response = try await supabase.schema("api").from("tools")
            .select("bundle_id")
            .range(from: 0, to: 4999)
            .execute()

        let rows = try JSONDecoder().decode([ToolBundleMembershipResponse].self, from: response.data)
        return rows.reduce(into: [:]) { counts, row in
            guard let bundleId = row.bundle_id.flatMap(UUID.init(uuidString:)) else { return }
            counts[bundleId, default: 0] += 1
        }
    }

    private func validateOwnershipCompatibility(toolIds: [UUID], forBundleId bundleId: UUID) async throws {
        guard !toolIds.isEmpty else { return }
        guard let bundle = try await fetch(byId: bundleId) else {
            throw ToolBundleError.notFound
        }

        for toolId in toolIds {
            guard let tool = try await ToolService.shared.fetch(byId: toolId) else { continue }
            if tool.companyId != bundle.companyId {
                throw ToolBundleError.incompatibleOwnership
            }
        }
    }
}

private struct ToolBundleMembershipResponse: Decodable {
    let bundle_id: String?
}

// MARK: - Errors

enum ToolBundleError: LocalizedError {
    case invalidData
    case notFound
    case incompatibleOwnership

    var errorDescription: String? {
        switch self {
        case .invalidData: return "Invalid bundle data"
        case .notFound: return "Bundle not found"
        case .incompatibleOwnership: return "Tools can only be added to bundles with the same ownership scope"
        }
    }
}
