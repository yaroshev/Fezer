import SwiftUI

/// Horizontal pill-style bar that lets the user switch between project phases.
/// Appears below the custom navigation header when Project Manager mode is active.
struct ProjectPhaseSwitcherBar: View {
    // MARK: - Inputs
    let phases: [ProjectPhase]
    @Binding var selectedPhase: ProjectPhase?
    var onAddPhase: () -> Void = {}
    var onEditPhase: (ProjectPhase) -> Void = { _ in }
    var onDeletePhase: (ProjectPhase) -> Void = { _ in }
    /// Shown for drawings with no `phase_id`; editable via `onEditUnassigned`.
    var unassignedTitle: String = "Unassigned"
    var onEditUnassigned: (() -> Void)? = nil

    @State private var isExpanded: Bool = false

    // MARK: - Appearance Constants
    private struct Const {
        static let barHeight: CGFloat = 44
        static let horizontalPadding: CGFloat = 8
        static let controlCircle: CGFloat = 36
    }

    var body: some View {
        Group {
            if isExpanded {
                expandedChrome
                    .transition(phaseExpandTransition)
            } else {
                collapsedFloatingChevron
                    .transition(phaseCollapseTransition)
            }
        }
        .zIndex(101)
        .animation(.spring(response: 0.42, dampingFraction: 0.86, blendDuration: 0.15), value: isExpanded)
    }

    /// Gray bar + pills (only when expanded).
    private var expandedChrome: some View {
        ZStack(alignment: .trailing) {
            expandedRow
        }
        .frame(minHeight: Const.barHeight + 8)
        .clipped()
        .padding(.vertical, 4)
        .padding(.horizontal, Const.horizontalPadding)
        .background(
            Rectangle()
                .fill(Color(.systemGray6))
        )
    }

    /// No track background — trailing accent chevron only (floating).
    /// Same vertical footprint as `expandedChrome` so the chevron stays aligned when collapsing/expanding.
    private var collapsedFloatingChevron: some View {
        ZStack(alignment: .trailing) {
            HStack(alignment: .center, spacing: 0) {
                Spacer(minLength: 0)
                Button {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { isExpanded = true }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: Const.controlCircle, height: Const.controlCircle)
                        .background(Circle().fill(Color.accentColor))
                        .shadow(color: Color.accentColor.opacity(0.28), radius: 6, x: 0, y: 3)
                        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Expand phases")
            }
        }
        .frame(minHeight: Const.barHeight + 8)
        .padding(.vertical, 4)
        .padding(.horizontal, Const.horizontalPadding)
    }

    /// Expanded content enters by sliding down from the header seam; collapsing falls downward.
    private var phaseExpandTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: -phaseMotionDistance).combined(with: .opacity),
            removal: .offset(y: phaseMotionDistance * 0.85).combined(with: .opacity)
        )
    }

    private var phaseCollapseTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: -phaseMotionDistance * 0.35).combined(with: .opacity),
            removal: .offset(y: -phaseMotionDistance * 0.5).combined(with: .opacity)
        )
    }

    private var phaseMotionDistance: CGFloat { 28 }

    // MARK: - Expanded (pills → plus → chevron)

    private var expandedRow: some View {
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
                            onEdit: { onEditPhase(phase) },
                            onDelete: { onDeletePhase(phase) }
                        )
                    }
                    PhasePill(
                        title: unassignedTitle,
                        isSelected: selectedPhase == nil,
                        onTap: { withAnimation(.easeInOut) { selectedPhase = nil } },
                        onEdit: onEditUnassigned,
                        onDelete: nil
                    )
                }
                .frame(height: Const.barHeight)
            }

            Rectangle()
                .fill(Color(.separator))
                .frame(width: 1)
                .frame(height: 26)

            Button(action: onAddPhase) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: Const.controlCircle, height: Const.controlCircle)
                    .background(Circle().fill(Color.accentColor))
                    .shadow(color: Color.accentColor.opacity(0.18), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add phase")

            Rectangle()
                .fill(Color(.separator))
                .frame(width: 1)
                .frame(height: 26)

            Button {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { isExpanded = false }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: Const.controlCircle, height: Const.controlCircle)
                    .background(Circle().fill(Color(.tertiarySystemFill)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Collapse phases")
        }
    }
}

// MARK: - Pill Subview
private struct PhasePill: View {
    let title: String
    let isSelected: Bool
    let onTap: () -> Void
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    private var pillLabel: some View {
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

    var body: some View {
        Group {
            if onEdit != nil || onDelete != nil {
                Button(action: onTap) { pillLabel }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if let onEdit {
                            Button {
                                onEdit()
                            } label: {
                                Label(onDelete == nil ? "Edit label" : "Edit", systemImage: "pencil")
                            }
                        }
                        if let onDelete {
                            Button(role: .destructive) {
                                onDelete()
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
            } else {
                Button(action: onTap) { pillLabel }
                    .buttonStyle(.plain)
            }
        }
    }
}
