import SwiftUI

/// Represents a named alignment reference point used to synchronise document layers.
/// The `x` and `y` values are stored as normalised coordinates (0...1) relative to the
/// project‐level coordinate system so they can be mapped to any document size.
struct AlignmentPin: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var x: Double
    var y: Double
    
    init(id: UUID = UUID(), name: String, x: Double, y: Double) {
        self.id = id
        self.name = name
        self.x = x
        self.y = y
    }
    
    /// Convenience accessor for working with `CGPoint`s.
    var point: CGPoint {
        get { CGPoint(x: x, y: y) }
        set {
            x = newValue.x
            y = newValue.y
        }
    }
}

extension AlignmentPin {
    /// Generates four default pins positioned roughly at the corners of the document.
    static func defaultPins() -> [AlignmentPin] {
        [
            AlignmentPin(name: "A", x: 0.25, y: 0.25),
            AlignmentPin(name: "B", x: 0.75, y: 0.25),
            AlignmentPin(name: "C", x: 0.25, y: 0.75),
            AlignmentPin(name: "D", x: 0.75, y: 0.75)
        ]
    }
} 