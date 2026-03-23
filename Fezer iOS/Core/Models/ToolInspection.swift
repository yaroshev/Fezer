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

// MARK: - Tool Inspection Template Insert

struct ToolInspectionTemplateInsert: Encodable {
    let id: String
    let tool_id: String
    let created_by: String
    let name: String
    let fields: [InspectionFieldCodable]
    let default_reminder_days: Int
    let created_at: String
    let updated_at: String

    init(from template: ToolInspectionTemplate) {
        id = template.id.uuidString
        tool_id = template.toolId.uuidString
        created_by = template.createdBy.uuidString
        name = template.name
        fields = template.fields.map { f in
            InspectionFieldCodable(id: f.id.uuidString, type: f.type.rawValue, label: f.label, required: f.required, options: f.options)
        }
        default_reminder_days = template.defaultReminderDays
        created_at = Formatters.iso8601.string(from: template.createdAt)
        updated_at = Formatters.iso8601.string(from: template.updatedAt ?? template.createdAt)
    }
}

extension InspectionFieldCodable {
    init(id: String, type: String, label: String, required: Bool, options: [String]?) {
        self.id = id
        self.type = type
        self.label = label
        self.required = required
        self.options = options
    }
}

// MARK: - Tool Inspection Template Response

struct ToolInspectionTemplateResponse: Codable {
    let id: String
    let tool_id: String
    let created_by: String
    let name: String
    let fields: [InspectionFieldCodable]?
    let default_reminder_days: Int?
    let created_at: String
    let updated_at: String?

    func toTemplate() -> ToolInspectionTemplate? {
        guard let templateId = UUID(uuidString: id),
              let toolUUID = UUID(uuidString: tool_id),
              let createdByUUID = UUID(uuidString: created_by) else { return nil }
        let fieldDefs = (fields ?? []).compactMap { $0.toDefinition() }
        return ToolInspectionTemplate(
            id: templateId,
            toolId: toolUUID,
            createdBy: createdByUUID,
            name: name,
            fields: fieldDefs,
            defaultReminderDays: default_reminder_days ?? 30,
            createdAt: Formatters.parseISO8601(created_at),
            updatedAt: updated_at.flatMap { Formatters.parseISO8601($0) }
        )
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

// MARK: - Tool Inspection Response & Insert

struct ToolInspectionResponse: Codable {
    let id: String
    let tool_id: String
    let template_id: String
    let performed_by: String
    let performed_at: String
    fileprivate let state: StateJSON?
    let photo_urls: [String]?
    let next_inspection_due: String?
    let reminder_identifier: String?
    let created_at: String

    func toInspection() -> ToolInspection? {
        guard let inspectionId = UUID(uuidString: id),
              let toolUUID = UUID(uuidString: tool_id),
              let templateUUID = UUID(uuidString: template_id),
              let performedByUUID = UUID(uuidString: performed_by) else { return nil }
        return ToolInspection(
            id: inspectionId,
            toolId: toolUUID,
            templateId: templateUUID,
            performedBy: performedByUUID,
            performedAt: Formatters.parseISO8601(performed_at),
            state: state?.toFieldValues() ?? [:],
            photoUrls: photo_urls ?? [],
            nextInspectionDue: next_inspection_due.flatMap { Formatters.parseDateOnly($0) },
            reminderIdentifier: reminder_identifier,
            createdAt: Formatters.parseISO8601(created_at)
        )
    }
}

/// Decodes JSONB state: keys are field IDs, values are String, Double, or [String]
private struct StateJSON: Codable {
    let storage: [String: JSONValue]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: JSONValue].self) {
            storage = dict
        } else {
            storage = [:]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storage)
    }

    func toFieldValues() -> [String: InspectionFieldValue] {
        storage.compactMapValues { jv in
            switch jv {
            case .string(let s): return .text(s)
            case .number(let d): return .number(d)
            case .array(let a): return .photos(a)
            case .null: return nil
            }
        }
    }
}

private enum JSONValue: Codable {
    case string(String)
    case number(Double)
    case array([String])
    case null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null; return }
        if let s = try? c.decode(String.self) { self = .string(s); return }
        if let d = try? c.decode(Double.self) { self = .number(d); return }
        if let i = try? c.decode(Int.self) { self = .number(Double(i)); return }
        if let a = try? c.decode([String].self) { self = .array(a); return }
        throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unexpected state value")
    }
}

struct ToolInspectionInsert: Encodable {
    let id: String
    let tool_id: String
    let template_id: String
    let performed_by: String
    let performed_at: String
    fileprivate let state: [String: EncodableStateValue]
    let photo_urls: [String]
    let next_inspection_due: String?
    let reminder_identifier: String?
    let created_at: String

    init(from inspection: ToolInspection) {
        id = inspection.id.uuidString
        tool_id = inspection.toolId.uuidString
        template_id = inspection.templateId.uuidString
        performed_by = inspection.performedBy.uuidString
        performed_at = Formatters.iso8601.string(from: inspection.performedAt)
        state = inspection.state.mapValues { EncodableStateValue.from($0) }
        photo_urls = inspection.photoUrls
        next_inspection_due = inspection.nextInspectionDue.map { Self.dateOnly($0) }
        reminder_identifier = inspection.reminderIdentifier
        created_at = Formatters.iso8601.string(from: inspection.createdAt)
    }

    private static func dateOnly(_ d: Date) -> String {
        let cal = Calendar.current
        return String(cal.component(.year, from: d)) + "-" +
            String(format: "%02d", cal.component(.month, from: d)) + "-" +
            String(format: "%02d", cal.component(.day, from: d))
    }
}

private enum EncodableStateValue: Encodable {
    case string(String)
    case number(Double)
    case array([String])
    static func from(_ v: InspectionFieldValue) -> EncodableStateValue {
        switch v {
        case .text(let s): return .string(s)
        case .number(let d): return .number(d)
        case .photos(let a): return .array(a)
        }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let d): try c.encode(d)
        case .array(let a): try c.encode(a)
        }
    }
}
