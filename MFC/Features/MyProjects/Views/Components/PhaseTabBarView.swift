import SwiftUI

// MARK: - PhaseTabBarView
/// Horizontal pill-style tab bar used inside `ProjectDetailView` to switch between project phases.
/// - Parameters:
///   - phases: list of phases for the current project.
///   - selectedPhase: two-way binding to currently selected phase (optional → unassigned docs).
///   - onPlusTapped: called when the user taps the + button.
///   - onLongPress: called when the user long-presses on a phase (edit / delete).
struct PhaseTabBarView: View {
    let phases: [ProjectPhase]
    @Binding var selectedPhase: ProjectPhase?

    var onPlusTapped: () -> Void
    var onLongPress: (ProjectPhase) -> Void

    // MARK: - Appearance
    private struct Constants {
        static let barHeight: CGFloat = 44
        static let horizontalPadding: CGFloat = 8
        static let capsulePadding: CGFloat = 6
    }

    var body: some View {
        ZStack {
            // Background capsule-ish bar
            RoundedRectangle(cornerRadius: Constants.barHeight / 2)
                .fill(Color.clear)
            // Scrollable pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(phases) { phase in
                        PhasePill(phase: phase, isSelected: phase.id == selectedPhase?.id) {
                            withAnimation(.easeInOut) {
                                selectedPhase = phase
                            }
                        } onLongPress: {
                            onLongPress(phase)
                        }
                    }
                    // "Unassigned" pill for items without a phase
                    Button(action: {
                        withAnimation(.easeInOut) {
                            selectedPhase = nil
                        }
                    }) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(selectedPhase == nil ? Color.blue : Color.gray.opacity(0.5))
                                .frame(width: 8, height: 8)
                            Text("Unassigned")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(selectedPhase == nil ? .primary : .secondary)
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 14)
                        .background(
                            Capsule()
                                .fill(selectedPhase == nil ? Color.blue.opacity(0.15) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Constants.horizontalPadding)
                .frame(height: Constants.barHeight)
            }
            // Plus button overlay right
            HStack {
                Spacer()
                Button(action: onPlusTapped) {
                    Image(systemName: "plus")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(width: Constants.barHeight * 0.8, height: Constants.barHeight * 0.8)
                        .background(
                            Circle()
                                .fill(Color.blue)
                        )
                }
                .padding(.trailing, Constants.horizontalPadding)
            }
        }
        .frame(height: Constants.barHeight)
        .padding(.horizontal, 16)
    }
}

// Pill view
private struct PhasePill: View {
    let phase: ProjectPhase
    let isSelected: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                // Dot
                Circle()
                    .fill(isSelected ? Color.blue : Color.gray.opacity(0.5))
                    .frame(width: 8, height: 8)
                // Name
                Text(phase.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(isSelected ? .primary : .secondary)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 14)
            .background(
                Capsule()
                    .fill(isSelected ? Color.blue.opacity(0.15) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    onLongPress()
                }
        )
    }
}

#Preview {
    let samplePhases = [
        ProjectPhase(projectId: UUID(), name: "Phase 1"),
        ProjectPhase(projectId: UUID(), name: "Phase 2"),
        ProjectPhase(projectId: UUID(), name: "Phase 3")
    ]
    return PhaseTabBarView(
        phases: samplePhases,
        selectedPhase: .constant(samplePhases.first),
        onPlusTapped: {},
        onLongPress: { _ in }
    )
    .preferredColorScheme(.dark)
} 