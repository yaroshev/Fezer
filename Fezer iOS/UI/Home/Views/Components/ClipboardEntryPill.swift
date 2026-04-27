import SwiftUI

/// Matches `ScorePill` chrome: 40pt circle (Home top-leading slot, same as `ClipboardEntryPill` / map inventory).
struct HomeTopChromeCircleButton: View {
    let systemImage: String
    var accessibilityLabel: String
    var accessibilityHint: String? = nil
    var onTap: () -> Void

    private let circleDiameter: CGFloat = 40

    var body: some View {
        Button(action: onTap) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .homeTopChromeLiquidDisk(diameter: circleDiameter)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .applyAccessibilityHint(accessibilityHint)
    }
}

private extension View {
    @ViewBuilder
    func applyAccessibilityHint(_ hint: String?) -> some View {
        if let hint {
            self.accessibilityHint(hint)
        } else {
            self
        }
    }
}

/// Matches `ScorePill` chrome: 40pt circle — `list.clipboard` reads as a clipboard with lines.
struct ClipboardEntryPill: View {
    var onTap: () -> Void

    var body: some View {
        HomeTopChromeCircleButton(
            systemImage: "list.clipboard.fill",
            accessibilityLabel: "Clipboard",
            accessibilityHint: "Opens local notes and lists on this device",
            onTap: onTap
        )
    }
}
