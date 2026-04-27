import SwiftUI

/// Context-aware action card that replaces the executive brief / empty state in the Orb strip.
/// Adapts between a compact collapsed form and a fully detailed expanded form driven by `minimize`
/// (0 = full detail, 1 = compact one-liner).
struct ActionCardView<QuickActions: View>: View {
    let card: ActionCard
    let minimize: CGFloat
    let onPrimary: () -> Void
    var onSecondary: (() -> Void)? = nil
    @ViewBuilder var quickActions: () -> QuickActions

    @State private var showQuickActions = false

    private var detailT: Double { Double(1 - minimize) }
    private var tintColor: Color { Color.named(card.tint) }
    private let contentShift: CGFloat = 12

    var body: some View {
        ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                headerRow
                if card.primaryLabel.isEmpty == false {
                    actionButton
                }
            }
            .opacity(showQuickActions ? 0 : 1)
            .offset(y: showQuickActions ? 0 : contentShift)
            .allowsHitTesting(!showQuickActions)

            quickActions()
                .offset(y: showQuickActions ? contentShift : 0)
                .opacity(showQuickActions ? 1 : 0)
                .allowsHitTesting(showQuickActions)
        }
        .animation(.easeInOut(duration: 0.22), value: showQuickActions)
        .overlay(alignment: .topTrailing) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                showQuickActions.toggle()
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showQuickActions ? "Back to action card" : "More actions")
        }
        .onChange(of: card) { _, _ in
            showQuickActions = false
        }
    }

    // MARK: - Header (icon + text + trailing chevron)

    private var headerRow: some View {
        let iconSide: CGFloat = 38 - 4 * minimize
        let corner: CGFloat = 11 - minimize
        let titleSize: CGFloat = 15.5 - 1.5 * minimize

        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: card.icon)
                .font(.system(size: 17 - 2 * minimize, weight: .semibold))
                .foregroundStyle(tintColor)
                .frame(width: iconSide, height: iconSide)
                .background(
                    tintColor.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: corner, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 3) {
                if let tag = card.tag {
                    Text(tag)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(tintColor)
                        .tracking(0.5)
                        .frame(maxHeight: 18 * detailT)
                        .opacity(detailT)
                        .clipped()
                }

                Text(card.headline)
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(minimize > 0.5 ? 1 : 3)
                    .fixedSize(horizontal: false, vertical: minimize < 0.5)

                Text(card.body)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(minimize > 0.5 ? 1 : 4)
                    .frame(maxHeight: minimize > 0.85 ? 0 : nil)
                    .opacity(detailT)
                    .clipped()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 34)

            if minimize > 0.55 {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.bottom, 10 * (1 - minimize))
    }

    // MARK: - Action button

    private var actionButton: some View {
        Button(action: onPrimary) {
            Text(card.primaryLabel)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    tintColor.linearGradient,
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .frame(height: 46 * (1 - minimize))
        .opacity(detailT)
        .clipped()
        .allowsHitTesting(minimize < 0.75)
    }
}

// MARK: - Color helper

private extension Color {
    static func named(_ name: String) -> Color {
        switch name {
        case "orange": return .orange
        case "green":  return .green
        case "blue":   return .blue
        case "purple": return .purple
        case "red":    return .red
        case "indigo": return .indigo
        case "teal":   return .teal
        default:       return .blue
        }
    }

    var linearGradient: LinearGradient {
        LinearGradient(
            colors: [self, self.opacity(0.82)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
