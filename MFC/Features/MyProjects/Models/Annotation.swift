import SwiftUI
import UIKit

// MARK: - Annotation Model
/// Represents a user-drawn item created in markup mode on a blueprint layer.
struct Annotation: Identifiable, Hashable {
    enum Kind: Hashable {
        case pin                 // single point
        case line                // line with two endpoints
        case doubleLine          // two parallel lines (represented by two end-points and offset)
        case square              // rectangle (start→end diagonal)
    }
    
    let id: UUID = UUID()
    let kind: Kind
    var startPoint: CGPoint      // Normalised 0-1 coordinates relative to layer size
    var endPoint: CGPoint?       // For lines / double lines; `nil` for pins
    var createdAt: Date = Date()

    // Reporting data
    var title: String = ""
    var beforeImage: UIImage? = nil
    var afterImage: UIImage? = nil
    var documents: [URL] = []           // PDF or other file URLs
    var comment: String = ""
    var progress: Double = 0 // 0-100 percentage

    // Vertices for complex shapes (e.g., polygon). For square this holds 4 points.
    var vertices: [CGPoint] = []

    // Convenience for pin creation
    init(pinAt point: CGPoint) {
        self.kind = .pin
        self.startPoint = point
        self.endPoint = nil
    }

    // Convenience for single / double line creation
    init(kind: Kind, from start: CGPoint, to end: CGPoint) {
        self.kind = kind
        self.startPoint = start
        self.endPoint = end

        if kind == .square {
            // Build rectangle vertices TL TR BR BL
            let tl = CGPoint(x: min(start.x, end.x), y: min(start.y, end.y))
            let br = CGPoint(x: max(start.x, end.x), y: max(start.y, end.y))
            let tr = CGPoint(x: br.x, y: tl.y)
            let bl = CGPoint(x: tl.x, y: br.y)
            self.vertices = [tl, tr, br, bl]
        }
    }
} 