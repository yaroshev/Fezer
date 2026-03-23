import Foundation

// MARK: - Tool Category Model

struct ToolCategory: Identifiable, Codable, Hashable {
    let id: UUID
    let createdBy: UUID
    var name: String
    var color: String?
    var icon: String?
    var sortOrder: Int
    let createdAt: Date
    var updatedAt: Date?

    init(
        id: UUID = UUID(),
        createdBy: UUID,
        name: String,
        color: String? = nil,
        icon: String? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.createdBy = createdBy
        self.name = name
        self.color = color
        self.icon = icon
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Supabase Response

struct ToolCategoryResponse: Codable {
    let id: String
    let created_by: String
    let name: String
    let color: String?
    let icon: String?
    let sort_order: Int?
    let created_at: String?
    let updated_at: String?

    func toToolCategory() -> ToolCategory? {
        guard let uuid = UUID(uuidString: id),
              let createdBy = UUID(uuidString: created_by) else { return nil }
        return ToolCategory(
            id: uuid,
            createdBy: createdBy,
            name: name,
            color: color,
            icon: icon,
            sortOrder: sort_order ?? 0,
            createdAt: (created_at).flatMap(Formatters.parseISO8601) ?? Date(),
            updatedAt: (updated_at).flatMap(Formatters.parseISO8601)
        )
    }
}

// MARK: - Supabase Insert

struct ToolCategoryInsert: Codable {
    let id: String
    let created_by: String
    let name: String
    let color: String?
    let icon: String?
    let sort_order: Int
    let created_at: String
    let updated_at: String

    init(from category: ToolCategory) {
        self.id = category.id.uuidString
        self.created_by = category.createdBy.uuidString
        self.name = category.name
        self.color = category.color
        self.icon = category.icon
        self.sort_order = category.sortOrder
        self.created_at = Formatters.iso8601.string(from: category.createdAt)
        self.updated_at = Formatters.iso8601.string(from: category.updatedAt ?? category.createdAt)
    }
}
