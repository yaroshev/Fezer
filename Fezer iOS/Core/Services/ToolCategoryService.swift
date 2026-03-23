import Foundation
import Supabase

@MainActor
class ToolCategoryService: ObservableObject {
    static let shared = ToolCategoryService()

    private let supabase = SupabaseService.shared.supabaseClient

    @Published var categories: [ToolCategory] = []
    @Published var isLoading = false
    @Published var error: String?

    private init() {}

    // MARK: - Fetch

    func fetchAll() async throws -> [ToolCategory] {
        let response = try await supabase.from("tool_categories")
            .select()
            .order("sort_order", ascending: true)
            .order("name", ascending: true)
            .execute()
        let items = try JSONDecoder().decode([ToolCategoryResponse].self, from: response.data)
        return items.compactMap { $0.toToolCategory() }
    }

    func refresh() async {
        isLoading = true
        error = nil
        do {
            categories = try await fetchAll()
        } catch let e {
            self.error = e.localizedDescription
        }
        isLoading = false
    }

    // MARK: - Mutate

    func create(name: String, color: String? = nil, icon: String? = nil, sortOrder: Int = 0) async throws -> ToolCategory {
        guard let userId = AuthManager.shared.currentUser?.id else {
            throw ToolCategoryServiceError.notAuthenticated
        }
        let category = ToolCategory(
            createdBy: userId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            color: color,
            icon: icon,
            sortOrder: sortOrder
        )
        let response = try await supabase.from("tool_categories")
            .insert(ToolCategoryInsert(from: category))
            .select()
            .single()
            .execute()
        guard let created = try JSONDecoder().decode(ToolCategoryResponse.self, from: response.data).toToolCategory() else {
            throw ToolCategoryServiceError.invalidData
        }
        if !categories.contains(where: { $0.id == created.id }) {
            categories.append(created)
            categories.sort { $0.sortOrder < $1.sortOrder || ($0.sortOrder == $1.sortOrder && $0.name < $1.name) }
        }
        return created
    }

    func update(_ category: ToolCategory) async throws -> ToolCategory {
        struct UpdatePayload: Encodable {
            let name: String
            let color: String?
            let icon: String?
            let sort_order: Int
            let updated_at: String
        }
        let payload = UpdatePayload(
            name: category.name,
            color: category.color,
            icon: category.icon,
            sort_order: category.sortOrder,
            updated_at: Formatters.iso8601.string(from: Date())
        )
        let response = try await supabase.from("tool_categories")
            .update(payload)
            .eq("id", value: category.id.uuidString)
            .select()
            .single()
            .execute()
        guard let updated = try JSONDecoder().decode(ToolCategoryResponse.self, from: response.data).toToolCategory() else {
            throw ToolCategoryServiceError.invalidData
        }
        if let idx = categories.firstIndex(where: { $0.id == updated.id }) {
            categories[idx] = updated
        }
        return updated
    }

    func delete(_ category: ToolCategory) async throws {
        try await supabase.from("tool_categories")
            .delete()
            .eq("id", value: category.id.uuidString)
            .execute()
        categories.removeAll { $0.id == category.id }
    }
}

enum ToolCategoryServiceError: LocalizedError {
    case notAuthenticated
    case invalidData

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "You must be signed in to manage categories"
        case .invalidData: return "Invalid category data"
        }
    }
}
