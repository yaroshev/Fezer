import SwiftUI

/// Scratchpad FAB: **tap** = new page; **long-press** = open actions menu. When the menu is open, uses the same **×** affordance as the map FAB.
struct ScratchpadPlusFABTrailing: View {
    @Binding var menuExpanded: Bool
    var onNewPage: () -> Void

    @State private var isPressing = false
    @State private var didPressHaptic = false

    private var showDismissStyle: Bool { menuExpanded }

    var body: some View {
        Image(systemName: showDismissStyle ? "xmark" : "plus")
            .font(.system(size: showDismissStyle ? 18 : 22, weight: .bold))
            .foregroundColor(showDismissStyle ? .primary : .white)
            .frame(width: 56, height: 56)
            .background(showDismissStyle ? Color(.systemGray4) : Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 4)
            .scaleEffect(isPressing ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPressing)
            .contentShape(Circle())
            .onTapGesture {
                if showDismissStyle {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        menuExpanded = false
                    }
                } else {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onNewPage()
                }
            }
            .onLongPressGesture(
                minimumDuration: 0.35,
                maximumDistance: 80,
                pressing: { pressing in
                    isPressing = pressing
                    if pressing, !didPressHaptic {
                        didPressHaptic = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    if !pressing { didPressHaptic = false }
                },
                perform: {
                    guard !showDismissStyle else { return }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        menuExpanded = true
                    }
                }
            )
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(showDismissStyle ? "Close menu" : "New page")
            .accessibilityHint(showDismissStyle ? "" : "Hold to open the actions menu")
    }
}
