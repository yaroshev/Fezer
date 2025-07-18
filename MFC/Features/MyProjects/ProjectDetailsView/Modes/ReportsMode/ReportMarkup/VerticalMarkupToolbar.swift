import SwiftUI

/// Simplified vertical markup toolbar – always vertical, all tools visible.
/// It can be repositioned by dragging the top "|||" gripper which now shows
/// as horizontal bars for a clearer affordance.
struct VerticalMarkupToolbar: View {
    // MARK: Bindings passed from the parent view
    @Binding var selectedTool: ReportMarkupTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool

    // MARK: Internal state
    /// Persistent offset of the toolbar from its original anchor.
    @State private var accumulatedOffset: CGSize = .zero
    /// Transient drag delta provided by the current gesture; managed by SwiftUI for smoothness.
    @GestureState private var dragOffset: CGSize = .zero

    /// Indicates whether the toolbar is collapsed into the single “sandwich” button.
    @State private var isCollapsed: Bool = false

    /// Tool palette – adjust order here to change visual layout.
    private let tools: [ReportMarkupTool] = [
        .pin, .line, .doubleLine, .square, .circle, .arrow, .freehand, .text, .measure
    ]

    // MARK: Body
    var body: some View {
        Group {
            if isCollapsed {
                collapsedButton
            } else {
                expandedToolbar
            }
        }
        // Apply the accumulated + transient drag offset so the toolbar (collapsed or expanded)
        // can be freely repositioned by the user.
        .offset(x: accumulatedOffset.width + dragOffset.width,
                y: accumulatedOffset.height + dragOffset.height)
        // Smooth spring animation for collapse / expand transitions.
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isCollapsed)
    }

    // MARK: - Sub-views

    /// Full, expanded toolbar with all tools visible.
    private var expandedToolbar: some View {
        VStack(spacing: 14) {
            // Gripper handle (top)
            dragHandle

            Divider()

            // Tool buttons
            ForEach(tools) { tool in
                toolButton(for: tool)
            }
        }
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 2)
        )
        .frame(width: 56)
    }

    /// Compact "blue sandwich" button shown when collapsed.
    private var collapsedButton: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 20, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 48, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.accentColor)
                    .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 2)
            )
            .contentShape(Rectangle()) // enlarge tap/drag area
            .gesture(dragGesture)
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { isCollapsed.toggle() }
            }
    }

    /// Drag gesture shared between collapsed and expanded states.
    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .updating($dragOffset) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                // Persist final offset when drag completes.
                accumulatedOffset.width += value.translation.width
                accumulatedOffset.height += value.translation.height
            }
    }

    // MARK: Helper views
    /// Horizontal "||" gripper that controls drag movement
    private var dragHandle: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.secondary)
            .padding(.vertical, 2)
            .contentShape(Rectangle()) // enlarge hit area
            .gesture(dragGesture)
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { isCollapsed.toggle() }
            }
    }
    private func toolButton(for tool: ReportMarkupTool) -> some View {
        Button {
            selectedTool = tool
            strokeWidth = tool.strokeWidth
            selectedColor = tool.defaultColor
            isDrawingEnabled = true
        } label: {
            Image(systemName: tool.systemImage)
                .font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44)
                .foregroundColor(selectedTool == tool ? .white : tool.defaultColor)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(selectedTool == tool ? tool.defaultColor : Color(.systemGray5))
                )
        }
        .buttonStyle(.plain)
        .help(tool.title)
    }
}

