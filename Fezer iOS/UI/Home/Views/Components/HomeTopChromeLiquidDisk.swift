import SwiftUI

// MARK: - Liquid Glass (iOS 26+)
// See: https://developer.apple.com/documentation/SwiftUI/Applying-Liquid-Glass-to-custom-views
// `glassEffect` + `GlassEffectContainer` combine and morph; pre-26 we approximate with material + hairline.

extension View {
    /// Circular “control disk” in the home top chrome: **Liquid Glass** on iOS 26 when available,
    /// `Material` + stroke below; solid disk when **Reduce Transparency** is on.
    func homeTopChromeLiquidDisk(diameter: CGFloat) -> some View {
        modifier(HomeTopChromeLiquidDiskModifier(diameter: diameter))
    }
}

private struct HomeTopChromeLiquidDiskModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var diameter: CGFloat

    func body(content: Content) -> some View {
        let framed = content.frame(width: diameter, height: diameter)
        if reduceTransparency {
            framed
                .background { Circle().fill(Color(.secondarySystemGroupedBackground)) }
        } else if #available(iOS 26.0, *) {
            // `interactive()` makes Liquid Glass “grab” the touch for fluid motion — it feels
            // laggy and “heavy” on small toolbar circles; plain `.regular` keeps glass look with snappy taps.
            framed
                .glassEffect(.regular, in: Circle())
        } else {
            framed
                .background { Circle().fill(.ultraThinMaterial) }
                .overlay {
                    Circle()
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.1), lineWidth: 0.5)
                }
        }
    }
}
