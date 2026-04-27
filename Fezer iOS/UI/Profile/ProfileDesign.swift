import SwiftUI

/// Design tokens for Profile — dark mode contrast, 2026 aesthetic
enum ProfileDesign {
    
    /// Elevated card background — slightly lighter than the page in dark mode
    static func cardBackground(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(.tertiarySystemGroupedBackground)
            : Color(.systemBackground)
    }
    
    /// Page background
    static func pageBackground(colorScheme: ColorScheme) -> Color {
        Color(.systemGroupedBackground)
    }
    
    /// Shadow for light mode only — dark mode uses border instead
    static func cardShadow(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? .clear : Color.black.opacity(0.06)
    }
    
    static let cornerRadius: CGFloat = 16
    static let cornerStyle: RoundedCornerStyle = .continuous
}

// MARK: - Profile Card Modifier
struct ProfileCardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    
    func body(content: Content) -> some View {
        content
            .background(ProfileDesign.cardBackground(colorScheme: colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: ProfileDesign.cornerRadius, style: ProfileDesign.cornerStyle))
            .overlay(
                RoundedRectangle(cornerRadius: ProfileDesign.cornerRadius, style: ProfileDesign.cornerStyle)
                    .strokeBorder(
                        colorScheme == .dark ? Color.primary.opacity(0.1) : Color.clear,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: ProfileDesign.cardShadow(colorScheme: colorScheme),
                radius: colorScheme == .dark ? 0 : 8,
                x: 0,
                y: 2
            )
    }
}

extension View {
    func profileCardStyle() -> some View {
        modifier(ProfileCardStyle())
    }
}
