/// AnnotationModel.swift
/// --------------------
/// Represents textual note linked to a `ShapeModel` via `shapeId`.
/// Stored inside draft for offline editing.

import Foundation

public struct AnnotationModel: Identifiable, Codable, Equatable {
    /// Identifier of the blueprint/page this annotation belongs to. Optional for backward compatibility.
    public var pageId: UUID?
    public let id: UUID
    public let shapeId: UUID
    // MARK: - Core Textual Content
    public var title: String?
    public var description: String?

    // Legacy catch-all text field – kept for backward compatibility
    public var text: String

    // MARK: - Dates
    public var startDate: Date?
    public var expectedEndDate: Date?
    public var endDate: Date?

    // If the `endDate` surpasses `expectedEndDate`, capture the reason
    public var delayReason: String?

    // MARK: - Media & Attachments
    public var beforePhotoIds: [UUID]?
    public var afterPhotoIds: [UUID]?
    public var documentIds: [UUID]?

    // MARK: - Status & Progress
    public enum Status: String, Codable, CaseIterable {
        case scheduled, inProgress, complete
    }
    public var status: Status = .scheduled
    /// 0…1 linear progress value. Respected only when status == .inProgress
    public var progress: Double = 0
    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(),
                shapeId: UUID,
                pageId: UUID? = nil,
                title: String? = nil,
                description: String? = nil,
                text: String = "",
                startDate: Date? = nil,
                expectedEndDate: Date? = nil,
                endDate: Date? = nil,
                delayReason: String? = nil,
                beforePhotoIds: [UUID]? = nil,
                afterPhotoIds: [UUID]? = nil,
                documentIds: [UUID]? = nil,
                status: Status = .scheduled,
                progress: Double = 0,
                createdAt: Date = Date(),
                updatedAt: Date = Date()) {
        self.id = id
        self.shapeId = shapeId
        self.pageId = pageId
        self.title = title
        self.description = description
        self.text = text
        self.startDate = startDate
        self.expectedEndDate = expectedEndDate
        self.endDate = endDate
        self.delayReason = delayReason
        self.beforePhotoIds = beforePhotoIds
        self.afterPhotoIds = afterPhotoIds
        self.documentIds = documentIds
        self.status = status
        self.progress = progress
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Legacy convenience initialiser (shapeId + text) retained for existing call-sites.
    public init(id: UUID = UUID(), shapeId: UUID, text: String) {
        self.init(id: id, shapeId: shapeId, pageId: nil, title: nil, description: nil, text: text)
    }
} 