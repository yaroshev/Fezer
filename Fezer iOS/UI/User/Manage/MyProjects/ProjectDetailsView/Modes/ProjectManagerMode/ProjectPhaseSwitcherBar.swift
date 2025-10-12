import SwiftUI

/// Horizontal pill-style bar that lets the user switch between project phases.
/// Appears below the custom navigation header when Project Manager mode is active.
struct ProjectPhaseSwitcherBar: View {
    // MARK: - Inputs
    let phases: [ProjectPhase]
    @Binding var selectedPhase: ProjectPhase?
    var onAddPhase: () -> Void = {}
    var onEditPhase: (ProjectPhase) -> Void = { _ in }

    // MARK: - Appearance Constants
    private struct Const {
        static let barHeight: CGFloat = 44
        static let horizontalPadding: CGFloat = 8
    }

    var body: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(phases, id: \.id) { phase in
                        PhasePill(
                            title: phase.name,
                            isSelected: phase.id == selectedPhase?.id,
                            onTap: {
                                withAnimation(.easeInOut) { selectedPhase = phase }
                            },
                            onLongPress: { onEditPhase(phase) }
                        )
                    }
                    // Unassigned pill
                    PhasePill(
                        title: "Unassigned",
                        isSelected: selectedPhase == nil,
                        onTap: { withAnimation(.easeInOut) { selectedPhase = nil } },
                        onLongPress: {}
                    )
                }
                .frame(height: Const.barHeight)
            }
            // Inline small blue FAB add button
            Button(action: onAddPhase) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.accentColor))
                    .shadow(color: Color.accentColor.opacity(0.18), radius: 4, x: 0, y: 2)
            }
            .padding(.trailing, Const.horizontalPadding)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, Const.horizontalPadding)
        .background(
            Rectangle()
                .fill(Color(.systemGray6))
        )
        .zIndex(101)
    }
}

// MARK: - Pill Subview
private struct PhasePill: View {
    let title: String
    let isSelected: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 18)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.accentColor : Color(.systemGray4))
                )
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in onLongPress() }
        )
    }
} 