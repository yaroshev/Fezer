import Foundation

// MARK: - Tool Tag Model

struct ToolTag: Identifiable, Codable, Hashable {
    let id: UUID
    let createdBy: UUID
    var name: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        createdBy: UUID,
        name: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.createdBy = createdBy
        self.name = name
        self.createdAt = createdAt
    }
}

// MARK: - Supabase Response

struct ToolTagResponse: Codable {
    let id: String
    let created_by: String
    let name: String
    let created_at: String?

    func toToolTag() -> ToolTag? {
        guard let uuid = UUID(uuidString: id),
              let createdBy = UUID(uuidString: created_by) else { return nil }
        return ToolTag(
            id: uuid,
            createdBy: createdBy,
            name: name,
            createdAt: (created_at).flatMap(Formatters.parseISO8601) ?? Date()
        )
    }
}

// MARK: - Supabase Insert

struct ToolTagInsert: Codable {
    let id: String
    let created_by: String
    let name: String
    let created_at: String

    init(from tag: ToolTag) {
        self.id = tag.id.uuidString
        self.created_by = tag.createdBy.uuidString
        self.name = tag.name
        self.created_at = Formatters.iso8601.string(from: tag.createdAt)
    }
}
