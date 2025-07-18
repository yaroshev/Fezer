import SwiftUI
import UIKit
import Foundation

// MARK: - PDF Markup Tool Models

/// Represents the different types of markup tools available in the PDF markup toolbar
enum PDFMarkupTool: String, CaseIterable, Identifiable {
    case eraser = "eraser"
    case pen = "pen"
    case marker = "marker"
    case pencil = "pencil"
    case highlighter = "highlighter"
    case text = "text"
    case signature = "signature"
    case magnifier = "magnifier"
    case colorPicker = "color_picker"
    case addItem = "add_item"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .eraser: return "Eraser"
        case .pen: return "Pen"
        case .marker: return "Marker"
        case .pencil: return "Pencil"
        case .highlighter: return "Highlighter"
        case .text: return "Text"
        case .signature: return "Signature"
        case .magnifier: return "Magnifier"
        case .colorPicker: return "Color"
        case .addItem: return "Add"
        }
    }
    
    var systemImage: String {
        switch self {
        case .eraser: return "eraser"
        case .pen: return "pencil.tip"
        case .marker: return "pencil.tip.crop.circle"
        case .pencil: return "pencil"
        case .highlighter: return "highlighter"
        case .text: return "textformat"
        case .signature: return "signature"
        case .magnifier: return "magnifyingglass"
        case .colorPicker: return "paintpalette"
        case .addItem: return "plus"
        }
    }
    
    var defaultColor: Color {
        switch self {
        case .eraser: return .gray
        case .pen: return .black
        case .marker: return .red
        case .pencil: return .gray
        case .highlighter: return .yellow
        case .text: return .black
        case .signature: return .blue
        case .magnifier: return .blue
        case .colorPicker: return .primary
        case .addItem: return .blue
        }
    }
    
    var strokeWidth: CGFloat {
        switch self {
        case .eraser: return 10.0
        case .pen: return 2.0
        case .marker: return 4.0
        case .pencil: return 1.0
        case .highlighter: return 8.0
        case .text: return 0.0
        case .signature: return 2.0
        case .magnifier: return 0.0
        case .colorPicker: return 0.0
        case .addItem: return 0.0
        }
    }
    
    var opacity: Double {
        switch self {
        case .highlighter: return 0.4
        case .marker: return 0.8
        default: return 1.0
        }
    }
}

/// Represents the vertical markup tools for report mode
enum ReportMarkupTool: String, CaseIterable, Identifiable {
    case pin = "pin"
    case line = "line"
    case doubleLine = "double_line"
    case square = "square"
    case circle = "circle"
    case arrow = "arrow"
    case freehand = "freehand"
    case text = "text"
    case measure = "measure"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .pin: return "Pin"
        case .line: return "Line"
        case .doubleLine: return "Double Line"
        case .square: return "Rectangle"
        case .circle: return "Circle"
        case .arrow: return "Arrow"
        case .freehand: return "Freehand"
        case .text: return "Text"
        case .measure: return "Measure"
        }
    }
    
    var systemImage: String {
        switch self {
        case .pin: return "mappin.circle.fill"
        case .line: return "minus"
        case .doubleLine: return "equal"
        case .square: return "rectangle"
        case .circle: return "circle"
        case .arrow: return "arrow.up.right"
        case .freehand: return "scribble"
        case .text: return "textformat"
        case .measure: return "ruler"
        }
    }
    
    var defaultColor: Color {
        switch self {
        case .pin: return .red
        case .line: return .blue
        case .doubleLine: return .orange
        case .square: return .green
        case .circle: return .purple
        case .arrow: return .blue
        case .freehand: return .black
        case .text: return .black
        case .measure: return .yellow
        }
    }
    
    var strokeWidth: CGFloat {
        switch self {
        case .pin: return 0.0
        case .line, .doubleLine: return 2.0
        case .square, .circle: return 2.0
        case .arrow: return 2.0
        case .freehand: return 1.5
        case .text: return 0.0
        case .measure: return 1.0
        }
    }
}

/// Represents a markup annotation with drawing properties
struct MarkupAnnotation: Identifiable, Hashable {
    let id = UUID()
    let tool: PDFMarkupTool
    var color: Color
    var strokeWidth: CGFloat
    var opacity: Double
    var points: [CGPoint] = []
    var startPoint: CGPoint?
    var endPoint: CGPoint?
    var text: String = ""
    var boundingRect: CGRect = .zero
    let createdAt = Date()
    
    init(tool: PDFMarkupTool, color: Color? = nil, strokeWidth: CGFloat? = nil, opacity: Double? = nil) {
        self.tool = tool
        self.color = color ?? tool.defaultColor
        self.strokeWidth = strokeWidth ?? tool.strokeWidth
        self.opacity = opacity ?? tool.opacity
    }
}

/// Represents a report annotation with metadata
struct ReportAnnotation: Identifiable, Hashable {
    let id = UUID()
    let tool: ReportMarkupTool
    var color: Color
    var strokeWidth: CGFloat
    var startPoint: CGPoint
    var endPoint: CGPoint?
    var points: [CGPoint] = []
    var text: String = ""
    var title: String = ""
    var notes: String = ""

    // Support multiple before / after photos
    var beforeImages: [UIImage] = []
    var afterImages: [UIImage] = []

    // Status & progress
    var status: AnnotationStatus = .scheduled
    var progress: Double = 0.0

    // NEW: Optional fill color – when non-nil the shape will be rendered filled using this color.
    var fillColor: Color? = nil

    // NEW: Additional metadata for comprehensive reporting
    var attachments: [URL] = []            // Associated supporting documents
    var startDate: Date? = nil             // Planned/actual start date
    var finishDate: Date? = nil            // Actual finish date
    var expectedFinishDate: Date? = nil    // Expected finish, if delayed
    var delayReason: String = ""           // Explanation for delays

    var blueprintId: UUID? = nil // NEW – indicates which blueprint the annotation belongs to
    let createdAt = Date()
    
    // Updated initializer with optional blueprintId argument (defaults to nil for backward compatibility)
    init(tool: ReportMarkupTool, startPoint: CGPoint, color: Color? = nil, strokeWidth: CGFloat? = nil, blueprintId: UUID? = nil, fillColor: Color? = nil) {
        self.tool = tool
        self.startPoint = startPoint
        self.color = color ?? tool.defaultColor
        self.strokeWidth = strokeWidth ?? tool.strokeWidth
        self.blueprintId = blueprintId
        self.fillColor = fillColor
    }
}

// MARK: - Hashable Conformance
extension ReportAnnotation {
    static func == (lhs: ReportAnnotation, rhs: ReportAnnotation) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// Color palette for markup tools
struct MarkupColorPalette {
    static let colors: [Color] = [
        .black,
        .red,
        .orange,
        .yellow,
        .green,
        .blue,
        .purple,
        .pink,
        .brown,
        .gray,
        .white
    ]
    
    static let highlighterColors: [Color] = [
        .yellow,
        .green,
        .blue,
        .pink,
        .orange,
        .purple
    ]
}

/// Stroke width options for markup tools
struct MarkupStrokeWidth {
    static let options: [CGFloat] = [1.0, 2.0, 4.0, 6.0, 8.0, 12.0]
    
    static func displayName(for width: CGFloat) -> String {
        switch width {
        case 1.0: return "Fine"
        case 2.0: return "Medium"
        case 4.0: return "Bold"
        case 6.0: return "Extra Bold"
        case 8.0: return "Heavy"
        case 12.0: return "Ultra Heavy"
        default: return "\(Int(width))pt"
        }
    }
} 

enum AnnotationStatus: String, CaseIterable, Codable, Hashable {
    case scheduled
    case inProgress
    case complete
    
    var displayName: String {
        switch self {
        case .scheduled: return "Scheduled"
        case .inProgress: return "In Progress"
        case .complete: return "Complete"
        }
    }
} 