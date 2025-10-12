/// ShapeStyle.swift
/// ----------------
/// Styling params for a shape. Extracted from `ShapeModel` for clarity.
/// Supports Codable for storage and easy UI binding.

import SwiftUI

/// Supported fill patterns for shapes
public enum FillPattern: String, Codable, CaseIterable, Equatable {
    case solid      // regular solid fillColor
    case hatch45    // 45° hatch lines
    case crossHatch // 90° cross-hatching
    case dots       // dotted pattern
}

/// Border stroke pattern types
public enum StrokePattern: String, Codable, CaseIterable, Equatable {
    case solid
    case dashed
    case dotted
}

public struct ShapeStyle: Codable, Equatable {
    public var strokeColor: Color = .red
    public var fillColor: Color? = nil
    public var fillPattern: FillPattern = .solid
    public var strokePattern: StrokePattern = .solid
    public var lineWidth: CGFloat = 2.0
    public var opacity: Double = 1.0

    /// Default initializer retaining the predefined default values.
    public init() {}

    enum CodingKeys: String, CodingKey { case stroke, fill, pattern, strokePattern, lineWidth, opacity }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        strokeColor = try c.decode(Color.self, forKey: .stroke)
        fillColor = try c.decodeIfPresent(Color.self, forKey: .fill)
        fillPattern = try c.decodeIfPresent(FillPattern.self, forKey: .pattern) ?? .solid
        strokePattern = try c.decodeIfPresent(StrokePattern.self, forKey: .strokePattern) ?? .solid
        lineWidth = try c.decode(CGFloat.self, forKey: .lineWidth)
        opacity = try c.decode(Double.self, forKey: .opacity)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(strokeColor, forKey: .stroke)
        try c.encode(fillColor, forKey: .fill)
        try c.encode(fillPattern, forKey: .pattern)
        try c.encode(strokePattern, forKey: .strokePattern)
        try c.encode(lineWidth, forKey: .lineWidth)
        try c.encode(opacity, forKey: .opacity)
    }
}

import UIKit

extension UIColor {
    convenience init(_ swiftUIColor: Color) {
        // Use SwiftUI to UIKit bridging API
        self.init(cgColor: swiftUIColor.cgColor ?? UIColor.red.cgColor)
    }
} 