/// ShapeModel.swift
/// ---------------
/// Codable + Identifiable representation of a drawn shape.
/// Stores geometry as array of `CGPoint` in *page-space* so that shapes scale
/// with zoom. Styling is separated into `ShapeStyle`.
///
/// Persisted inside each `ReportDraft` through `DraftManager`.

import CoreGraphics
import Foundation
import SwiftUI

public struct ShapeModel: Identifiable, Codable, Equatable {
    public let id: UUID
    public var kind: String // enum to be refined later
    public var points: [CGPoint]
    public var style: ShapeStyle
    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(), kind: String, points: [CGPoint], style: ShapeStyle, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.kind = kind
        self.points = points
        self.style = style
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
} 