/// AnnotationPin.swift
/// -------------------
/// Represents a draggable pin that opens an AnnotationSheet when tapped.
/// Independent of shapes; stores absolute coordinates within a page.

import Foundation

public struct AnnotationPin: Identifiable, Codable, Equatable {
    public let id: UUID
    /// Identifier of the blueprint/page the pin sits on. Optional for backward compatibility.
    public var pageId: UUID?
    /// X coordinate in page space (points)
    public var x: Double
    /// Y coordinate in page space (points)
    public var y: Double

    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(), pageId: UUID? = nil, x: Double, y: Double, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.pageId = pageId
        self.x = x
        self.y = y
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}