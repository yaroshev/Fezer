import SwiftUI

// MARK: - QR Module Shape

enum QRModuleShape: String, CaseIterable, Identifiable, Equatable {
    case square = "Square"
    case roundedSquare = "Rounded"
    case circle = "Circle"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .square: return "square.fill"
        case .roundedSquare: return "app.fill"
        case .circle: return "circle.fill"
        }
    }
}

// MARK: - QR Eye Style

enum QREyeStyle: String, CaseIterable, Identifiable, Equatable {
    case square = "Square"
    case rounded = "Rounded"
    case circle = "Circle"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .square: return "square.fill"
        case .rounded: return "app.fill"
        case .circle: return "circle.fill"
        }
    }
}

// MARK: - Label Position

enum QRLabelPosition: String, CaseIterable, Identifiable, Equatable {
    case top = "Top"
    case bottom = "Bottom"

    var id: String { rawValue }
}

// MARK: - QR Design Style

struct QRDesignStyle {
    var moduleShape: QRModuleShape = .square
    var eyeOuterStyle: QREyeStyle = .square
    var eyeInnerStyle: QREyeStyle = .square

    var foregroundColor: UIColor = .black
    var backgroundColor: UIColor = .white

    var showLogo: Bool = true

    var showLabel: Bool = false
    var labelText: String = "SCAN HERE"
    var labelPosition: QRLabelPosition = .bottom

    var showItemName: Bool = true
    var showItemCode: Bool = true

    var showBorder: Bool = false
    var borderWidth: CGFloat = 3
    var borderColor: UIColor = .black
    var outerCornerRadius: CGFloat = 0

    var effectiveEyeColor: UIColor { foregroundColor }
}

// MARK: - Preset Color

struct QRPresetColor: Identifiable {
    let id: String
    let name: String
    let color: UIColor

    var swiftUI: Color { Color(color) }
}

extension QRPresetColor {
    static let foregrounds: [QRPresetColor] = [
        .init(id: "fg-black", name: "Black", color: .black),
        .init(id: "fg-charcoal", name: "Charcoal", color: UIColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1)),
        .init(id: "fg-navy", name: "Navy", color: UIColor(red: 0.10, green: 0.15, blue: 0.27, alpha: 1)),
        .init(id: "fg-blue", name: "Blue", color: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)),
        .init(id: "fg-forest", name: "Forest", color: UIColor(red: 0.10, green: 0.36, blue: 0.18, alpha: 1)),
        .init(id: "fg-wine", name: "Wine", color: UIColor(red: 0.42, green: 0.08, blue: 0.15, alpha: 1)),
        .init(id: "fg-white", name: "White", color: .white),
    ]

    static let backgrounds: [QRPresetColor] = [
        .init(id: "bg-white", name: "White", color: .white),
        .init(id: "bg-gray", name: "Light Gray", color: UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1)),
        .init(id: "bg-ivory", name: "Ivory", color: UIColor(red: 1.0, green: 0.97, blue: 0.93, alpha: 1)),
        .init(id: "bg-ice", name: "Ice Blue", color: UIColor(red: 0.93, green: 0.95, blue: 1.0, alpha: 1)),
        .init(id: "bg-yellow", name: "Yellow", color: UIColor(red: 1.0, green: 0.84, blue: 0.0, alpha: 1)),
        .init(id: "bg-dark", name: "Dark", color: UIColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1)),
    ]
}

// MARK: - QR Design Template

enum QRDesignTemplate: String, CaseIterable, Identifiable {
    case assetTag = "Asset Tag"
    case fieldReady = "Field Ready"
    case minimal = "Minimal"
    case branded = "Branded"
    case bold = "Bold"
    case dark = "Dark"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .assetTag: return "Clean label"
        case .fieldReady: return "High contrast"
        case .minimal: return "Just the code"
        case .branded: return "Fezer blue"
        case .bold: return "Big & clear"
        case .dark: return "Stays clean"
        }
    }

    var icon: String {
        switch self {
        case .assetTag: return "tag.fill"
        case .fieldReady: return "exclamationmark.triangle.fill"
        case .minimal: return "qrcode"
        case .branded: return "star.fill"
        case .bold: return "textformat.size.larger"
        case .dark: return "moon.fill"
        }
    }

    var style: QRDesignStyle {
        switch self {
        case .assetTag:
            var s = QRDesignStyle()
            s.showBorder = true
            s.borderWidth = 1
            s.borderColor = .systemGray3
            s.outerCornerRadius = 8
            return s

        case .fieldReady:
            var s = QRDesignStyle()
            s.backgroundColor = UIColor(red: 1.0, green: 0.84, blue: 0.0, alpha: 1)
            s.showLogo = false
            s.showLabel = true
            s.labelText = "SCAN WITH FEZER"
            s.labelPosition = .top
            s.showBorder = true
            s.borderWidth = 4
            return s

        case .minimal:
            var s = QRDesignStyle()
            s.showLogo = false
            s.showItemName = false
            s.showItemCode = false
            return s

        case .branded:
            var s = QRDesignStyle()
            s.moduleShape = .roundedSquare
            s.eyeOuterStyle = .rounded
            s.eyeInnerStyle = .circle
            s.foregroundColor = UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)
            s.outerCornerRadius = 16
            return s

        case .bold:
            var s = QRDesignStyle()
            s.moduleShape = .roundedSquare
            s.eyeOuterStyle = .rounded
            s.eyeInnerStyle = .rounded
            s.showLabel = true
            s.labelText = "SCAN HERE"
            s.labelPosition = .top
            s.showBorder = true
            s.borderWidth = 3
            s.outerCornerRadius = 12
            return s

        case .dark:
            var s = QRDesignStyle()
            s.moduleShape = .circle
            s.eyeOuterStyle = .circle
            s.eyeInnerStyle = .circle
            s.foregroundColor = .white
            s.backgroundColor = UIColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1)
            s.outerCornerRadius = 16
            return s
        }
    }
}
