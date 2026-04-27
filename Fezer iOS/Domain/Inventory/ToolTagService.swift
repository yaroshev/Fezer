import Foundation

struct ToolTag: Identifiable, Codable, Hashable {
    let id: UUID
    let createdBy: UUID
    var name: String
    let createdAt: Date

    init(id: UUID = UUID(), createdBy: UUID, name: String, createdAt: Date = Date()) {
        self.id = id; self.createdBy = createdBy; self.name = name; self.createdAt = createdAt
    }
}

@MainActor
class ToolTagService: ObservableObject {
    static let shared = ToolTagService()

    @Published var tags: [ToolTag] = []
    @Published var isLoading = false
    @Published var error: String?

    private init() {}

    func fetchAll() async throws -> [ToolTag] {
        let tools = try await Store.shared.tools(limit: 1000, offset: 0, archived: false)
        var seen = Set<String>()
        var result: [ToolTag] = []
        let userId = AuthManager.shared.currentUser?.id ?? UUID()
        for tool in tools {
            for tagName in tool.tagNames {
                let normalized = tagName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !normalized.isEmpty, !seen.contains(normalized.lowercased()) else { continue }
                seen.insert(normalized.lowercased())
                result.append(ToolTag(id: UUID(), createdBy: userId, name: normalized))
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func refresh() async {
        isLoading = true; error = nil
        do { tags = try await fetchAll() } catch let e { self.error = e.localizedDescription }
        isLoading = false
    }

    func create(name: String) async throws -> ToolTag {
        guard let userId = AuthManager.shared.currentUser?.id else { throw ToolTagServiceError.notAuthenticated }
        let tag = ToolTag(createdBy: userId, name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        if !tags.contains(where: { $0.name.lowercased() == tag.name.lowercased() }) {
            tags.append(tag); tags.sort { $0.name < $1.name }
        }
        return tag
    }

    func update(_ tag: ToolTag) async throws -> ToolTag {
        if let idx = tags.firstIndex(where: { $0.id == tag.id }) { tags[idx] = tag }
        return tag
    }

    func delete(_ tag: ToolTag) async throws { tags.removeAll { $0.id == tag.id } }
}

enum ToolTagServiceError: LocalizedError {
    case notAuthenticated, invalidData
    var errorDescription: String? {
        switch self { case .notAuthenticated: return "You must be signed in"; case .invalidData: return "Invalid tag data" }
    }
}
