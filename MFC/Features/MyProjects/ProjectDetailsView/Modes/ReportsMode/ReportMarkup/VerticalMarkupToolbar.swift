import SwiftUI

/// Vertical markup toolbar for report mode that displays tools on the right side of the screen
struct VerticalMarkupToolbar: View {
    @Binding var selectedTool: ReportMarkupTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool
    @Binding var isVerticalLayout: Bool
    let maxHeight: CGFloat?

    // NEW: local collapsed state
    @State private var isCollapsed: Bool = false

    // callbacks
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onClear: () -> Void

    // Drag gesture callback (provided by parent) so only handle triggers movement
    let onDragChanged: (DragGesture.Value) -> Void
    let onDragEnded: () -> Void

    var body: some View {
        Group {
            if isCollapsed {
                collapsedView
                    .transition(.move(edge: isVerticalLayout ? .trailing : .bottom).combined(with: .opacity))
            } else {
                fullToolbar
                    .transition(.move(edge: isVerticalLayout ? .trailing : .bottom).combined(with: .opacity))
            }
        }
    }

    // NEW: Extracted full toolbar content from existing implementation
    private var fullToolbar: some View {
        let buttons: some View = VStackOrHStack(vertical: isVerticalLayout, spacing: 16) {
            ForEach([ReportMarkupTool.pin, .line, .square, .circle, .arrow, .freehand, .text, .measure]) { tool in
                toolButton(for: tool)
            }
            // Removed drawingModeButton and action buttons per new design – those live in TopReportToolbar now.
        }

        let scrollWrappedButtons: some View = {
            if isVerticalLayout {
                ScrollView(.vertical, showsIndicators: false) { buttons }
            } else {
                ScrollView(.horizontal, showsIndicators: false) { buttons }
            }
        }()

        let container = Group {
            if isVerticalLayout {
                VStack(spacing: 0) {
                    // Only the DragHandle should be draggable
                    DragHandle(isToolbarVertical: isVerticalLayout)
                        .gesture(
                            DragGesture()
                                .onChanged(onDragChanged)
                                .onEnded { _ in
                                    onDragEnded()
                                }
                        )
                    scrollWrappedButtons
                    toolbarControls
                }
            } else {
                HStack(spacing: 0) {
                    // Only the DragHandle should be draggable
                    DragHandle(isToolbarVertical: isVerticalLayout)
                        .gesture(
                            DragGesture()
                                .onChanged(onDragChanged)
                                .onEnded { _ in
                                    onDragEnded()
                                }
                        )
                    scrollWrappedButtons
                    toolbarControls
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.15), radius: 12, x: -4, y: 0)
        )
        .frame(maxWidth: isVerticalLayout ? 80 : .infinity, maxHeight: maxHeight ?? .infinity)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .preference(key: ToolbarSizePreferenceKey.self, value: proxy.size)
            }
        )

        return container
    }

    // NEW: Collapsed representation
    private var collapsedView: some View {
        Button {
            withAnimation(.easeInOut) { isCollapsed.toggle() }
        } label: {
            DragHandle(isToolbarVertical: isVerticalLayout)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.2), radius: 4, x: -2, y: 0)
                )
        }
        .buttonStyle(.plain)
    }

    // NEW: Combined orientation + collapse controls
    private var toolbarControls: some View {
        VStackOrHStack(vertical: isVerticalLayout, spacing: 8) {
            orientationToggleButton
            collapseToggleButton
        }
    }

    // NEW: Collapse toggle that lives inside expanded toolbar
    private var collapseToggleButton: some View {
        Button {
            withAnimation(.easeInOut) { isCollapsed.toggle() }
        } label: {
            Image(systemName: isVerticalLayout ? "chevron.forward" : "chevron.down")
                .font(.system(size: 16, weight: .medium))
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.15))
                )
        }
        .padding(isVerticalLayout ? .top : .leading, 8)
    }

    // Toggle orientation button
    private var orientationToggleButton: some View {
        Button {
            withAnimation(.easeInOut) { isVerticalLayout.toggle() }
        } label: {
            Image(systemName: isVerticalLayout ? "arrow.up.and.down" : "arrow.left.and.right")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.primary)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.15))
                )
        }
        .padding(.top, isVerticalLayout ? 12 : 0)
        .padding(.leading, isVerticalLayout ? 0 : 12)
    }

    // Helper to switch stack orientation generically
    @ViewBuilder
    private func VStackOrHStack<Content: View>(vertical: Bool, spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        if vertical {
            VStack(spacing: spacing, content: content)
        } else {
            HStack(spacing: spacing, content: content)
        }
    }

    // MARK: - Tool Button
    @ViewBuilder
    private func toolButton(for tool: ReportMarkupTool) -> some View {
        Button {
            selectedTool = tool
            // Reset drawing parameters to tool defaults to ensure visibility
            strokeWidth = tool.strokeWidth
            selectedColor = tool.defaultColor
            isDrawingEnabled = true
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(selectedTool == tool ? tool.defaultColor : Color.clear)
                        .frame(width: 44, height: 44)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selectedTool == tool ? Color.clear : tool.defaultColor.opacity(0.3), lineWidth: 1)
                        )
                    
                    Image(systemName: tool.systemImage)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(selectedTool == tool ? .white : tool.defaultColor)
                }
                
                // Tool indicator for stroke-based tools
                if tool.strokeWidth > 0 && selectedTool == tool {
                    RoundedRectangle(cornerRadius: tool.strokeWidth / 2)
                        .fill(selectedColor)
                        .frame(width: 24, height: max(2, tool.strokeWidth))
                        .shadow(color: selectedColor.opacity(0.3), radius: 2, x: 0, y: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .help(tool.title)
    }
    
    // MARK: - Drawing Mode Button
    // (Removed – now part of TopReportToolbar)
    
    // MARK: - Action Button
    // (Removed – undo/redo/clear now part of TopReportToolbar)
}

// MARK: - Preview
#Preview {
    ZStack {
        Color(.systemGray6)
            .ignoresSafeArea()
        
        VerticalMarkupToolbar(
            selectedTool: .constant(.pin),
            selectedColor: .constant(.blue),
            strokeWidth: .constant(2.0),
            isDrawingEnabled: .constant(true),
            isVerticalLayout: .constant(true),
            maxHeight: nil,
            onUndo: {},
            onRedo: {},
            onClear: {},
            onDragChanged: { _ in },
            onDragEnded: {}
        )
    }
} 