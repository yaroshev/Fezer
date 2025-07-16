import SwiftUI

/// Horizontal PDF markup toolbar that displays Apple's markup tools at the bottom of the screen
struct PDFMarkupToolbar: View {
    @Binding var selectedTool: PDFMarkupTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isVerticalLayout: Bool
    let maxWidth: CGFloat?

    // NEW: local collapsed state
    @State private var isCollapsed: Bool = false
    @State private var showingColorPicker = false
    @State private var showingStrokeWidthPicker = false
    
    // Drag gesture callback (provided by parent) so only handle triggers movement
    let onDragChanged: ((DragGesture.Value) -> Void)?
    let onDragEnded: (() -> Void)?

    var body: some View {
        Group {
            if isCollapsed {
                collapsedView
                    .transition(.move(edge: isVerticalLayout ? .bottom : .leading).combined(with: .opacity))
            } else {
                expandedToolbar
                    .transition(.move(edge: isVerticalLayout ? .bottom : .leading).combined(with: .opacity))
            }
        }
    }

    // NEW: Extracted expanded toolbar content from previous body
    private var expandedToolbar: some View {
        let buttonsStack: some View = Group {
            if isVerticalLayout {
                VStack(spacing: 8) { toolButtons }
            } else {
                HStack(spacing: 8) { toolButtons }
            }
        }

        let scrollWrappedButtons: some View = {
            if isVerticalLayout {
                ScrollView(.vertical, showsIndicators: false) { buttonsStack }
            } else {
                ScrollView(.horizontal, showsIndicators: false) { buttonsStack }
            }
        }()

        let container = Group {
            if isVerticalLayout {
                VStack(spacing: 0) {
                    // Only the DragHandle should be draggable
                    DragHandle(isToolbarVertical: isVerticalLayout)
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    onDragChanged?(value)
                                }
                                .onEnded { _ in
                                    onDragEnded?()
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
                                .onChanged { value in
                                    onDragChanged?(value)
                                }
                                .onEnded { _ in
                                    onDragEnded?()
                                }
                        )
                    scrollWrappedButtons
                    toolbarControls
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: -2)
        )
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: ToolbarSizePreferenceKey.self, value: proxy.size)
            }
        )
        .frame(maxWidth: maxWidth ?? .infinity)

        return ZStack(alignment: .topLeading) {
            container
            if showingColorPicker { colorPickerOverlay.transition(.opacity) }
            if showingStrokeWidthPicker { strokeWidthPickerOverlay.transition(.opacity) }
        }
    }

    // NEW: Collapsed Representation
    private var collapsedView: some View {
        Button {
            withAnimation(.easeInOut) { isCollapsed.toggle() }
        } label: {
            DragHandle(isToolbarVertical: isVerticalLayout)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.regularMaterial)
                        .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: -2)
                )
        }
        .buttonStyle(.plain)
    }

    // NEW: Combine orientation and collapse buttons
    private var toolbarControls: some View {
        HStack(spacing: 8) {
            orientationToggleButton
            collapseToggleButton
        }
    }

    private var collapseToggleButton: some View {
        Button {
            withAnimation(.easeInOut) { isCollapsed.toggle() }
        } label: {
            Image(systemName: isVerticalLayout ? "chevron.backward" : "chevron.down")
                .font(.system(size: 16, weight: .medium))
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.15))
                )
        }
        .padding(isVerticalLayout ? .top : .leading, 8)
    }

    @ViewBuilder
    private var toolButtons: some View {
        Group {
            toolButton(for: .eraser)
            toolButton(for: .pen)
            toolButton(for: .marker)
            toolButton(for: .pencil)
            toolButton(for: .highlighter)
            toolButton(for: .text)
            toolButton(for: .signature)
            toolButton(for: .magnifier)
            // Color picker button and add item handled separately in original code, we keep them
            colorPickerButton
            toolButton(for: .addItem)
        }
    }

    private var orientationToggleButton: some View {
        Button {
            withAnimation(.easeInOut) { isVerticalLayout.toggle() }
        } label: {
            Image(systemName: isVerticalLayout ? "arrow.up.and.down" : "arrow.left.and.right")
                .font(.system(size: 16, weight: .medium))
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.15))
                )
        }
        .padding(isVerticalLayout ? .top : .leading, 8)
    }

    // MARK: - Tool Button
    @ViewBuilder
    private func toolButton(for tool: PDFMarkupTool) -> some View {
        Button {
            selectedTool = tool
            showingColorPicker = false
            showingStrokeWidthPicker = false
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(selectedTool == tool ? Color.accentColor : Color.clear)
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: tool.systemImage)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(selectedTool == tool ? .white : .primary)
                }
                
                // Tool indicator for stroke-based tools
                if tool.strokeWidth > 0 && selectedTool == tool {
                    RoundedRectangle(cornerRadius: tool.strokeWidth / 2)
                        .fill(selectedColor.opacity(tool.opacity))
                        .frame(width: 24, height: tool.strokeWidth)
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Color Picker Button
    @ViewBuilder
    private var colorPickerButton: some View {
        Button {
            withAnimation {
                showingColorPicker.toggle()
                showingStrokeWidthPicker = false
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(showingColorPicker ? Color.accentColor : Color.clear)
                    .frame(width: 44, height: 44)
                
                ZStack {
                    Circle()
                        .fill(selectedColor)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .stroke(Color.primary.opacity(0.3), lineWidth: 1)
                        )
                    
                    if selectedColor == .white {
                        Circle()
                            .stroke(Color.primary.opacity(0.5), lineWidth: 1)
                            .frame(width: 24, height: 24)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .onLongPressGesture {
            withAnimation {
                showingStrokeWidthPicker.toggle()
                showingColorPicker = false
            }
        }
    }
    
    // MARK: - Color Picker Overlay
    @ViewBuilder
    private var colorPickerOverlay: some View {
        VStack(spacing: 12) {
            // Regular colors
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(MarkupColorPalette.colors, id: \.self) { color in
                    colorSwatch(color: color)
                }
            }
            
            // Highlighter colors (if highlighter is selected)
            if selectedTool == .highlighter {
                Divider()
                
                Text("Highlighter Colors")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                    ForEach(MarkupColorPalette.highlighterColors, id: \.self) { color in
                        colorSwatch(color: color)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: -2)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
    
    // MARK: - Stroke Width Picker Overlay
    @ViewBuilder
    private var strokeWidthPickerOverlay: some View {
        VStack(spacing: 12) {
            Text("Stroke Width")
                .font(.caption)
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(MarkupStrokeWidth.options, id: \.self) { width in
                    strokeWidthSwatch(width: width)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: -2)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
    
    // MARK: - Color Swatch
    @ViewBuilder
    private func colorSwatch(color: Color) -> some View {
        Button {
            selectedColor = color
            showingColorPicker = false
        } label: {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Circle()
                            .stroke(Color.primary.opacity(0.3), lineWidth: 1)
                    )
                
                if color == selectedColor {
                    Circle()
                        .stroke(Color.accentColor, lineWidth: 3)
                        .frame(width: 36, height: 36)
                }
                
                if color == .white {
                    Circle()
                        .stroke(Color.primary.opacity(0.5), lineWidth: 1)
                        .frame(width: 32, height: 32)
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Stroke Width Swatch
    @ViewBuilder
    private func strokeWidthSwatch(width: CGFloat) -> some View {
        Button {
            strokeWidth = width
            showingStrokeWidthPicker = false
        } label: {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: width / 2)
                    .fill(selectedColor)
                    .frame(width: 40, height: width)
                
                Text(MarkupStrokeWidth.displayName(for: width))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(strokeWidth == width ? Color.accentColor.opacity(0.2) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview
#Preview {
    VStack {
        Spacer()
        
        PDFMarkupToolbar(
            selectedTool: .constant(.pen),
            selectedColor: .constant(.blue),
            strokeWidth: .constant(2.0),
            isVerticalLayout: .constant(false),
            maxWidth: nil,
            onDragChanged: nil,
            onDragEnded: nil
        )
    }
    .background(Color(.systemGray6))
} 