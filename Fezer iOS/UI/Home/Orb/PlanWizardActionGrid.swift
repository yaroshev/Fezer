import SwiftUI

/// 3×n grid of large tappable actions; content comes only from `options`.
struct PlanWizardActionGrid: View {
    let options: [PlanWizardActionOption]
    var accent: Color
    var onSelect: (PlanWizardActionOption) -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var cellStrokeOpacity: Double {
        colorScheme == .dark ? 0.1 : 0.06
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(options) { option in
                Button {
                    onSelect(option)
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: option.systemImage)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(accent)
                            .accessibilityHidden(true)
                        Text(option.displayLabel)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.85)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 72)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 12)
                        .background {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.primary.opacity(cellStrokeOpacity), lineWidth: 1)
                        }
                }
                .buttonStyle(PlanWizardActionGridButtonStyle(accent: accent))
                .accessibilityLabel(option.displayLabel)
                .accessibilityHint("Sets plan action to \(option.displayLabel)")
            }
        }
    }
}

private struct PlanWizardActionGridButtonStyle: ButtonStyle {
    var accent: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .overlay {
                if configuration.isPressed {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(accent.opacity(0.55), lineWidth: 2)
                }
            }
    }
}
