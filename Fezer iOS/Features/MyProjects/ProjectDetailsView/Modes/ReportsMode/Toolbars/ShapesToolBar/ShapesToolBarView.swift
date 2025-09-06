import SwiftUI

/// Vertical drawer containing shape annotation tools (placeholder icons for now).
/// Displayed on the leading edge when Mark-Up mode is active.
struct ShapesToolBarView: View {
    @ObservedObject var viewModel: ReportsModeViewModel

    // MARK: - Interaction State
    /// Whether the toolbar is collapsed (showing only the drag handle)
    @State private var isCollapsed: Bool = false

    /// Accumulated offset applied after drag gestures end
    @State private var accumulatedOffset: CGSize = .zero

    /// Temporary translation while an active drag gesture is in progress
    @GestureState private var dragOffset: CGSize = .zero
    
    struct ShapeTool: Identifiable {
        let id = UUID()
        let type: ReportsModeViewModel.ShapeToolType
        let systemName: String
        let color: Color
    }
    
    private let tools: [ShapeTool] = [
        .init(type: .pin,        systemName: "doc.fill",        color: .blue),
        .init(type: .line,       systemName: "minus",           color: .blue),
        .init(type: .equal,      systemName: "equal",           color: .orange),
        .init(type: .square,     systemName: "square",          color: .green),
        .init(type: .circle,     systemName: "circle",          color: .purple),
        .init(type: .freehand,   systemName: "scribble",        color: .blue),
        .init(type: .arrow,      systemName: "arrow.up.right",  color: .blue),
        .init(type: .text,       systemName: "textformat",      color: .black),
        .init(type: .measure,    systemName: "ruler",           color: .yellow)
    ]
    
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var detailsVM: ProjectDetailsViewModel
    
    var body: some View {
        // Combine accumulated offset with in-progress drag translation
        let totalOffset = CGSize(width: accumulatedOffset.width + dragOffset.width,
                                 height: accumulatedOffset.height + dragOffset.height)

        VStack(spacing: 0) {
            // Drag handle (also used to collapse / expand toolbar)
            MinimalDragHandle(color: colorScheme == .dark ? .white : .black)
                .padding(.top, 8)
                .padding(.bottom, 8)
                // Increase tappable area beyond the small bar itself
                .contentShape(Rectangle())
                .onTapGesture {
                    // Toggle collapsed state with spring animation
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        isCollapsed.toggle()
                    }
                }

            if !isCollapsed {
                Divider()
                    .frame(height: 1)
                    .background(Color.gray.opacity(0.3))
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)

                VStack(spacing: 16) {
                    ForEach(tools) { tool in
                        ShapeToolButton(tool: tool, isSelected: viewModel.selectedShapeTool == tool.type) {
                            viewModel.select(shapeTool: tool.type, projectId: detailsVM.project.id)
                        }
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
            }
        }
        .padding(.top, 8) // Move bar closer to top
        .padding(.horizontal, 4)
        .background(
            BlurView(style: .systemMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        )
        .shadow(color: Color.black.opacity(0.10), radius: 6, x: 0, y: 2)
        // Adjust width depending on collapsed state (anchored on the drag handle — leading edge)
        .frame(width: isCollapsed ? 40 : 64, alignment: .topLeading)
        // Apply drag offsets
        .offset(totalOffset)
        // Animate offset and width changes smoothly
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: totalOffset)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isCollapsed)
        // Register drag gesture on the whole toolbar
        .gesture(
            DragGesture()
                .updating($dragOffset) { value, state, _ in
                    state = value.translation
                }
                .onEnded { value in
                    // Persist the translation when the drag finishes
                    accumulatedOffset.width += value.translation.width
                    accumulatedOffset.height += value.translation.height
                }
        )
    }
}

private struct MinimalDragHandle: View {
    let color: Color

    // The visible width of each dash
    private let dashWidth: CGFloat = 16
    // Height of each dash
    private let dashHeight: CGFloat = 2

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<3) { _ in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .frame(width: dashWidth, height: dashHeight)
            }
        }
        .foregroundColor(color)
        .opacity(0.6)
        // Invisible padding around the whole sandwich for easier tap/drag
        .padding(10)
    }
}

struct ShapeToolButton: View {
    let tool: ShapesToolBarView.ShapeTool
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        ToolbarIconButton(
            systemName: tool.systemName,
            color: isSelected ? .blue : tool.color,
            size: 24,
            background: isSelected ? Color.blue.opacity(0.2) : .white,
            action: onTap
        )
        .padding(.vertical, 2)
    }
} 
