import SwiftUI

/// Animated multi-color edge glow used while the clipboard is being structurised by AI.
/// Visually similar to the Siri / Apple Intelligence "screen edge breathes color" effect.
///
/// Drawn as a rounded inner stroke with a sweeping `AngularGradient`, blurred outward, on top of
/// the clipboard layer but below interactive chrome. Fully ignored by hit-testing.
struct ScratchpadEdgeGlowOverlay: View {
    var isActive: Bool
    /// Base width of the visible glow band at the trough of the pulse.
    /// Kept slim — the pulse animation will breathe it wider for emphasis.
    var lineWidth: CGFloat = 3

    @State private var rotation: Double = 0
    /// 0…1 breathing value driving both opacity and stroke thickness in unison.
    @State private var pulse: CGFloat = 0

    private let palette: [Color] = [
        Color(red: 0.42, green: 0.52, blue: 0.98),  // periwinkle
        Color(red: 0.32, green: 0.78, blue: 0.92),  // sapphire pulse
        Color(red: 0.62, green: 0.48, blue: 0.98),  // soft violet
        Color(red: 0.98, green: 0.68, blue: 0.32),  // warm amber spark
        Color(red: 0.42, green: 0.52, blue: 0.98)   // close the loop
    ]

    /// Tunables for the breathing pulse (mid-speed, ~1.05s in / 1.05s out).
    private let pulsePeriod: Double = 1.05
    /// Stroke width multiplier at the peak of the pulse (1.0 = no growth).
    private let thicknessSwell: CGFloat = 2.4
    /// Opacity range — trough → peak — applied to both rings.
    private let minOuterOpacity: Double = 0.22
    private let maxOuterOpacity: Double = 0.85
    private let minInnerOpacity: Double = 0.32
    private let maxInnerOpacity: Double = 1.0

    var body: some View {
        GeometryReader { geo in
            let shape = RoundedRectangle(cornerRadius: screenCornerRadius(in: geo), style: .continuous)
            // Single source of truth for the pulse curve: thickness + brightness move together.
            let p = isActive ? pulse : 0
            let baseWidth = lineWidth + (lineWidth * (thicknessSwell - 1) * p)
            let outerWidth = baseWidth * 2.2
            let innerWidth = baseWidth
            let outerOpacity = minOuterOpacity + (maxOuterOpacity - minOuterOpacity) * Double(p)
            let innerOpacity = minInnerOpacity + (maxInnerOpacity - minInnerOpacity) * Double(p)

            ZStack {
                // Outer wash — diffuse breathing color across the whole frame edge.
                shape
                    .strokeBorder(
                        AngularGradient(
                            gradient: Gradient(colors: palette),
                            center: .center,
                            angle: .degrees(rotation)
                        ),
                        lineWidth: outerWidth
                    )
                    .blur(radius: 14)
                    .opacity(isActive ? outerOpacity : 0)
                // Inner crisper ring — gives the edge a defined "light tube" feel.
                shape
                    .strokeBorder(
                        AngularGradient(
                            gradient: Gradient(colors: palette),
                            center: .center,
                            angle: .degrees(-rotation * 0.85)
                        ),
                        lineWidth: innerWidth
                    )
                    .blur(radius: 1.5)
                    .opacity(isActive ? innerOpacity : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .compositingGroup()
            .blendMode(.plusLighter)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.35), value: isActive)
        .onAppear { startAnimationsIfNeeded() }
        .onChange(of: isActive) { _, on in
            if on {
                startAnimationsIfNeeded()
            } else {
                // Reset pulse so when re-activated it starts from the trough (slim/dim) again.
                pulse = 0
            }
        }
    }

    private func startAnimationsIfNeeded() {
        guard isActive else { return }
        // Continuous rotation of the angular gradient (the "sweep") — slow & hypnotic.
        withAnimation(.linear(duration: 5.0).repeatForever(autoreverses: false)) {
            rotation = 360
        }
        // Mid-speed breathing pulse drives BOTH opacity and stroke thickness for a single
        // coherent "inhale ↔ exhale" beat. ~1s in / 1s out feels alive without being twitchy.
        withAnimation(.easeInOut(duration: pulsePeriod).repeatForever(autoreverses: true)) {
            pulse = 1
        }
    }

    private func screenCornerRadius(in geo: GeometryProxy) -> CGFloat {
        let insets = geo.safeAreaInsets
        let strongestInset = max(insets.top, insets.bottom, insets.leading, insets.trailing)
        let hasRoundedDisplay = insets.bottom > 0 || insets.leading > 0 || insets.trailing > 0 || insets.top > 30

        guard hasRoundedDisplay else { return 0 }

        // iOS does not expose the physical display corner radius publicly. The safe-area cutouts
        // are the closest stable signal and track the same hardware curves across iPhone/iPad sizes.
        let shortSide = min(geo.size.width, geo.size.height)
        let upperBound = shortSide * 0.18
        let lowerBound: CGFloat = strongestInset >= 30 ? 32 : 18

        return min(max(strongestInset, lowerBound), upperBound)
    }
}

#Preview {
    ZStack {
        Color(.systemBackground).ignoresSafeArea()
        Text("Structurising…")
            .font(.title3.weight(.semibold))
            .foregroundStyle(.secondary)
        ScratchpadEdgeGlowOverlay(isActive: true)
    }
}
