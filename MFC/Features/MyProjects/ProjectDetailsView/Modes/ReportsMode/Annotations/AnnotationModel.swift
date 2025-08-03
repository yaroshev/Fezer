/// AnnotationModel.swift
/// --------------------
/// Represents textual note linked to a `ShapeModel` via `shapeId`.
/// Stored inside draft for offline editing.

import Foundation

public struct AnnotationModel: Identifiable, Codable, Equatable {
    public let id: UUID
    public let shapeId: UUID
    public var text: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(), shapeId: UUID, text: String, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.shapeId = shapeId
        self.text = text
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
} 