import SwiftUI

/// Tuned palette: deep void + sapphire / periwinkle accents (distinct from default “AI cyan”).
/// Shared by `OrbView` and the home query bar search / assist toggle.
enum OrbPalette {
    static let voidTop = Color(red: 0.09, green: 0.11, blue: 0.18)
    static let voidMid = Color(red: 0.04, green: 0.05, blue: 0.10)
    static let voidDeep = Color(red: 0.01, green: 0.02, blue: 0.05)

    static let lightTop = Color(red: 0.97, green: 0.98, blue: 1.0)
    static let lightMid = Color(red: 0.90, green: 0.92, blue: 0.98)
    static let lightBottom = Color(red: 0.78, green: 0.83, blue: 0.94)

    static let mind = Color(red: 0.42, green: 0.52, blue: 0.98)
    static let pulse = Color(red: 0.32, green: 0.78, blue: 0.92)
    static let focus = Color(red: 0.62, green: 0.48, blue: 0.98)
}
