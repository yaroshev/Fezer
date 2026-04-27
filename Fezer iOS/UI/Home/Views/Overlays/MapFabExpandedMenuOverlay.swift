import SwiftUI

/// Map-only: layers, filter, pins, and **Find me** (recenter) shown when the primary FAB expands the menu above the control.
struct MapFabExpandedMenuOverlay: View {
    /// Matches `MapScreen.mapBottomChrome` / home FAB row bottom padding (`20 + keyboardBottomOverlap`) so chips clear the FAB when the keyboard is up.
    var fabStackBottomInset: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isFabExpanded: Bool
    @Binding var showPinsToolbar: Bool
    let onPinsToolbarOpened: () -> Void
    let onShowLayers: () -> Void
    let onShowFilters: () -> Void
    let onFindMe: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 12) {
                    if isFabExpanded {
                        Button(action: onShowLayers) {
                            labelChip(title: "Layers", systemImage: "square.stack.3d.up")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.12), value: isFabExpanded)
                        Button(action: onShowFilters) {
                            labelChip(title: "Filter", systemImage: "line.3.horizontal.decrease.circle")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.08), value: isFabExpanded)
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                let willOpen = !showPinsToolbar
                                showPinsToolbar.toggle()
                                if willOpen { onPinsToolbarOpened() }
                            }
                        }) {
                            labelChip(
                                title: "Pins",
                                systemImage: "mappin.and.ellipse",
                                circleColor: showPinsToolbar ? .red : .blue
                            )
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.04), value: isFabExpanded)
                        Button(action: onFindMe) {
                            labelChip(title: "Find me", systemImage: "location.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Find me")
                        .accessibilityHint("Recenter the map on your current location")
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.0), value: isFabExpanded)
                    }
                }
                .padding(.trailing, 20)
                // Above the FAB: inset + height + gap — avoids overlap with chip shadows (inset includes keyboard lift).
                .padding(.bottom, fabStackBottomInset + 56 + 10)
            }
        }
    }

    private var fabMenuPillLabelFill: Color {
        if colorScheme == .dark {
            return Color(white: 0.36)
        }
        return Color.black.opacity(0.7)
    }

    private func labelChip(title: String, systemImage: String, circleColor: Color = .blue) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    Capsule().fill(fabMenuPillLabelFill)
                )
            Image(systemName: systemImage)
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(circleColor)
                .clipShape(Circle())
        }
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
    }
}
