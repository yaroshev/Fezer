import Foundation

// Global models used across the Reports feature.

/// Type of report that can be generated.
public enum ReportType: String, CaseIterable, Codable {
    case progress, safety, inspection

    public var displayName: String { rawValue.capitalized }
}

/// Draft report stored locally before upload.
public struct ReportDraft: Identifiable, Codable, Equatable {
    public let id: UUID
    public let projectId: UUID
    public var title: String
    public var description: String?
    public var type: ReportType
    public var pageIds: [UUID]

    // New – persisted markup data
    public var shapes: [ShapeModel] = []
    public var annotations: [AnnotationModel] = []
    /// Stand-alone pins for arbitrary annotations
    public var annotationPins: [AnnotationPin] = []

    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(), projectId: UUID, title: String, description: String? = nil, type: ReportType, pageIds: [UUID], shapes: [ShapeModel] = [], annotations: [AnnotationModel] = [], annotationPins: [AnnotationPin] = [], createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.description = description
        self.type = type
        self.pageIds = pageIds
        self.shapes = shapes
        self.annotations = annotations
        self.annotationPins = annotationPins
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // Custom Codable to allow backward compatibility when shapes/annotations keys are absent
    enum CodingKeys: String, CodingKey {
        case id, projectId, title, description, type, pageIds, shapes, annotations, annotationPins, createdAt, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        projectId = try container.decode(UUID.self, forKey: .projectId)
        title = try container.decode(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        type = try container.decode(ReportType.self, forKey: .type)
        pageIds = try container.decode([UUID].self, forKey: .pageIds)
        shapes = try container.decodeIfPresent([ShapeModel].self, forKey: .shapes) ?? []
        annotations = try container.decodeIfPresent([AnnotationModel].self, forKey: .annotations) ?? []
        annotationPins = try container.decodeIfPresent([AnnotationPin].self, forKey: .annotationPins) ?? []
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(projectId, forKey: .projectId)
        try container.encode(title, forKey: .title)
        try container.encode(description, forKey: .description)
        try container.encode(type, forKey: .type)
        try container.encode(pageIds, forKey: .pageIds)
        try container.encode(shapes, forKey: .shapes)
        try container.encode(annotations, forKey: .annotations)
        try container.encode(annotationPins, forKey: .annotationPins)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
} 