import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adds Codable support to SwiftUI `Color` by serialising RGBA components.
extension Color: @retroactive Codable {
    private enum CodingKeys: String, CodingKey { case red, green, blue, alpha }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let red   = try container.decode(Double.self, forKey: .red)
        let green = try container.decode(Double.self, forKey: .green)
        let blue  = try container.decode(Double.self, forKey: .blue)
        let alpha = try container.decode(Double.self, forKey: .alpha)
        self = Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    public func encode(to encoder: Encoder) throws {
        #if canImport(UIKit)
        let uiColor = UIColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #else
        // Fallback to a reasonable default if UIKit is unavailable
        let (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0,0,0,1)
        #endif
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Double(red),   forKey: .red)
        try container.encode(Double(green), forKey: .green)
        try container.encode(Double(blue),  forKey: .blue)
        try container.encode(Double(alpha), forKey: .alpha)
    }
} 