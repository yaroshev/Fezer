import Foundation

// MARK: - Inspection Field Type

enum InspectionFieldType: String, Codable, CaseIterable {
    case text = "text"
    case number = "number"
    case photo = "photo"
    case dropdown = "dropdown"

    var displayName: String {
        switch self {
        case .text: return "Text"
        case .number: return "Number"
        case .photo: return "Photo"
        case .dropdown: return "Dropdown"
        }
    }

    var icon: String {
        switch self {
        case .text: return "textformat"
        case .number: return "number"
        case .photo: return "camera.fill"
        case .dropdown: return "list.bullet"
        }
    }
}

// MARK: - Inspection Field Definition

struct InspectionFieldDefinition: Identifiable, Codable, Hashable {
    let id: UUID
    var type: InspectionFieldType
    var label: String
    var required: Bool
    var options: [String]?

    init(id: UUID = UUID(), type: InspectionFieldType, label: String, required: Bool = false, options: [String]? = nil) {
        self.id = id
        self.type = type
        self.label = label
        self.required = required
        self.options = options
    }
}

// Codable helper for JSONB field decoding
struct InspectionFieldCodable: Codable {
    let id: String
    let type: String
    let label: String
    let required: Bool?
    let options: [String]?

    func toDefinition() -> InspectionFieldDefinition? {
        guard let uuid = UUID(uuidString: id), let t = InspectionFieldType(rawValue: type) else { return nil }
        return InspectionFieldDefinition(id: uuid, type: t, label: label, required: required ?? false, options: options)
    }
}

// MARK: - Tool Inspection Template

struct ToolInspectionTemplate: Identifiable, Codable {
    let id: UUID
    let toolId: UUID
    let createdBy: UUID
    var name: String
    var fields: [InspectionFieldDefinition]
    var defaultReminderDays: Int
    let createdAt: Date
    var updatedAt: Date?

    init(
        id: UUID = UUID(),
        toolId: UUID,
        createdBy: UUID,
        name: String,
        fields: [InspectionFieldDefinition] = [],
        defaultReminderDays: Int = 30,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.toolId = toolId
        self.createdBy = createdBy
        self.name = name
        self.fields = fields
        self.defaultReminderDays = defaultReminderDays
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Tool Inspection (submitted record)

struct ToolInspection: Identifiable {
    let id: UUID
    let toolId: UUID
    let templateId: UUID
    let performedBy: UUID
    let performedAt: Date
    /// Map of field_id (uuid string) -> value
    var state: [String: InspectionFieldValue]
    var photoUrls: [String]
    var nextInspectionDue: Date?
    var reminderIdentifier: String?
    let createdAt: Date

    init(
        id: UUID = UUID(),
        toolId: UUID,
        templateId: UUID,
        performedBy: UUID,
        performedAt: Date = Date(),
        state: [String: InspectionFieldValue] = [:],
        photoUrls: [String] = [],
        nextInspectionDue: Date? = nil,
        reminderIdentifier: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.toolId = toolId
        self.templateId = templateId
        self.performedBy = performedBy
        self.performedAt = performedAt
        self.state = state
        self.photoUrls = photoUrls
        self.nextInspectionDue = nextInspectionDue
        self.reminderIdentifier = reminderIdentifier
        self.createdAt = createdAt
    }
}

// MARK: - Inspection Field Value (text, number, or photo URLs)

enum InspectionFieldValue: Codable, Hashable {
    case text(String)
    case number(Double)
    case photos([String])

    var asText: String? {
        if case .text(let s) = self { return s }
        return nil
    }
    var asNumber: Double? {
        if case .number(let n) = self { return n }
        return nil
    }
    var asPhotos: [String]? {
        if case .photos(let p) = self { return p }
        return nil
    }
}
