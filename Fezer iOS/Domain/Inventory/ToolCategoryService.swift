import Foundation

@MainActor
class ToolCategoryService: ObservableObject {
    static let shared = ToolCategoryService()

    private let store = Store.shared

    @Published var categories: [Obj] = []
    @Published var isLoading = false
    @Published var error: String?

    private init() {}

    func fetchAll() async throws -> [Obj] {
        try await store.objects(type: .category, excludeArchived: false, limit: 1000, offset: 0)
            .sorted { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) || (($0.sortOrder ?? 0) == ($1.sortOrder ?? 0) && $0.name < $1.name) }
    }

    func refresh() async {
        isLoading = true; error = nil
        do { categories = try await fetchAll() } catch let e { self.error = e.localizedDescription }
        isLoading = false
    }

    func create(name: String, color: String? = nil, icon: String? = nil, sortOrder: Int = 0) async throws -> Obj {
        guard let userId = AuthManager.shared.currentUser?.id else { throw ToolCategoryServiceError.notAuthenticated }
        let orgId = try await store.ensurePersonalOrgId()
        let obj = Obj.category(name: name.trimmingCharacters(in: .whitespacesAndNewlines), orgId: orgId, color: color, icon: icon, sortOrder: sortOrder, createdBy: userId)
        try await store.insert(obj)
        guard let created = try await store.object(id: obj.id) else { throw ToolCategoryServiceError.invalidData }
        if !categories.contains(where: { $0.id == created.id }) {
            categories.append(created)
            categories.sort { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) || (($0.sortOrder ?? 0) == ($1.sortOrder ?? 0) && $0.name < $1.name) }
        }
        return created
    }

    func update(_ obj: Obj) async throws -> Obj {
        try await store.update(obj)
        guard let updated = try await store.object(id: obj.id) else { throw ToolCategoryServiceError.invalidData }
        if let idx = categories.firstIndex(where: { $0.id == updated.id }) { categories[idx] = updated }
        return updated
    }

    func delete(_ obj: Obj) async throws {
        try await store.delete(objectId: obj.id)
        categories.removeAll { $0.id == obj.id }
    }
}

enum ToolCategoryServiceError: LocalizedError {
    case notAuthenticated, invalidData
    var errorDescription: String? {
        switch self { case .notAuthenticated: return "You must be signed in"; case .invalidData: return "Invalid category data" }
    }
}
