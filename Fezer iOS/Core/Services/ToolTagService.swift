import Foundation
import Supabase

@MainActor
class ToolTagService: ObservableObject {
    static let shared = ToolTagService()

    private let supabase = SupabaseService.shared.supabaseClient

    @Published var tags: [ToolTag] = []
    @Published var isLoading = false
    @Published var error: String?

    private init() {}

    // MARK: - Fetch

    func fetchAll() async throws -> [ToolTag] {
        let response = try await supabase.from("tool_tags")
            .select()
            .order("name", ascending: true)
            .execute()
        let items = try JSONDecoder().decode([ToolTagResponse].self, from: response.data)
        return items.compactMap { $0.toToolTag() }
    }

    func refresh() async {
        isLoading = true
        error = nil
        do {
            tags = try await fetchAll()
        } catch let e {
            self.error = e.localizedDescription
        }
        isLoading = false
    }

    // MARK: - Mutate

    func create(name: String) async throws -> ToolTag {
        guard let userId = AuthManager.shared.currentUser?.id else {
            throw ToolTagServiceError.notAuthenticated
        }
        let tag = ToolTag(
            createdBy: userId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let response = try await supabase.from("tool_tags")
            .insert(ToolTagInsert(from: tag))
            .select()
            .single()
            .execute()
        guard let created = try JSONDecoder().decode(ToolTagResponse.self, from: response.data).toToolTag() else {
            throw ToolTagServiceError.invalidData
        }
        if !tags.contains(where: { $0.id == created.id }) {
            tags.append(created)
            tags.sort { $0.name < $1.name }
        }
        return created
    }

    func update(_ tag: ToolTag) async throws -> ToolTag {
        struct UpdatePayload: Encodable {
            let name: String
        }
        let response = try await supabase.from("tool_tags")
            .update(UpdatePayload(name: tag.name))
            .eq("id", value: tag.id.uuidString)
            .select()
            .single()
            .execute()
        guard let updated = try JSONDecoder().decode(ToolTagResponse.self, from: response.data).toToolTag() else {
            throw ToolTagServiceError.invalidData
        }
        if let idx = tags.firstIndex(where: { $0.id == updated.id }) {
            tags[idx] = updated
        }
        return updated
    }

    func delete(_ tag: ToolTag) async throws {
        try await supabase.from("tool_tags")
            .delete()
            .eq("id", value: tag.id.uuidString)
            .execute()
        tags.removeAll { $0.id == tag.id }
    }
}

enum ToolTagServiceError: LocalizedError {
    case notAuthenticated
    case invalidData

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "You must be signed in to manage tags"
        case .invalidData: return "Invalid tag data"
        }
    }
}
