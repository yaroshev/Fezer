import SwiftUI

/// Actions for the clipboard FAB (same stacking position as `MapFabExpandedMenuOverlay`).
struct ClipboardFabMenuOverlay: View {
    /// Matches `HomeView.homeFloatingBottomBar` bottom padding (`homeFloatingBottomBarInset + keyboardBottomOverlap`) so the menu stays above the + FAB while the keyboard is open.
    var fabStackBottomInset: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isFabExpanded: Bool
    var onClearAll: () -> Void
    var onShare: () -> Void
    var onStartPlan: () -> Void
    var onStructurise: () -> Void
    var isReadOnly: Bool = false
    var canShare: Bool = true
    /// `true` while a Structurise AI request is in flight for the active page; the action chip
    /// shows a spinner + "Structurising…" label and ignores additional taps.
    var isStructurising: Bool = false
    /// Disables Structurise when the page is empty / there's nothing to structure.
    var canStructurise: Bool = true

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 12) {
                    if isFabExpanded {
                        Button {
                            onStartPlan()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isFabExpanded = false
                            }
                        } label: {
                            labelChip(title: "Start a plan", systemImage: "checkmark.circle", circleColor: .green)
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.3), value: isFabExpanded)

                        if !isReadOnly {
                            Button {
                                guard !isStructurising, canStructurise else { return }
                                onStructurise()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    isFabExpanded = false
                                }
                            } label: {
                                structuriseChip()
                            }
                            .disabled(isStructurising || !canStructurise)
                            .opacity((isStructurising || !canStructurise) ? 0.55 : 1)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.29), value: isFabExpanded)

                            if canShare {
                                Button {
                                    onShare()
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        isFabExpanded = false
                                    }
                                } label: {
                                    labelChip(title: "Share note", systemImage: "person.2.fill", circleColor: .purple)
                                }
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                                .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.28), value: isFabExpanded)
                            }

                            Button {
                                onClearAll()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    isFabExpanded = false
                                }
                            } label: {
                                labelChip(title: "Clear page", systemImage: "trash", circleColor: .red)
                            }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.28), value: isFabExpanded)
                        }
                    }
                }
                .padding(.trailing, 20)
                .padding(.bottom, fabStackBottomInset + 56 + 10)
            }
        }
    }

    private var fabMenuPillLabelFill: Color {
        // Solid dark pill in light mode; in dark mode pure black caps disappear on the map/home chrome.
        if colorScheme == .dark {
            return Color(white: 0.36)
        }
        return Color.black.opacity(0.7)
    }

    private func structuriseChip() -> some View {
        let title = isStructurising ? "Structurising…" : "Structurise"
        return HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    Capsule().fill(fabMenuPillLabelFill)
                )
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [
                            Color(red: 0.42, green: 0.52, blue: 0.98),
                            Color(red: 0.62, green: 0.48, blue: 0.98)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 44, height: 44)
                if isStructurising {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
        }
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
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
