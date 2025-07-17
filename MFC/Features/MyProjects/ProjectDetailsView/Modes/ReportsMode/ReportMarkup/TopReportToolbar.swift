import SwiftUI

/// Top toolbar for report markup mode showing undo/redo, color and stroke selectors, and hand/draw toggle.
struct TopReportToolbar: View {
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool
    let undoAction: () -> Void
    let redoAction: () -> Void

    @State private var showingColorPicker = false
    @State private var showingStrokePicker = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button(action: undoAction) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(PlainButtonStyle())

                Button(action: redoAction) {
                    Image(systemName: "arrow.uturn.forward")
                }
                .buttonStyle(PlainButtonStyle())

                // Color picker toggle
                Button {
                    withAnimation { showingColorPicker.toggle(); showingStrokePicker = false }
                } label: {
                    Circle()
                        .fill(selectedColor)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle().stroke(Color.primary.opacity(0.3), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                // Stroke picker toggle
                Button {
                    withAnimation { showingStrokePicker.toggle(); showingColorPicker = false }
                } label: {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.primary)
                        .frame(width: 24, height: strokeWidth)
                }
                .buttonStyle(.plain)

                // Drawing / Hand tool toggle
                Button {
                    withAnimation { isDrawingEnabled.toggle() }
                } label: {
                    Image(systemName: isDrawingEnabled ? "hand.draw" : "hand.point.up.left")
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)

            if showingColorPicker {
                colorPicker
            } else if showingStrokePicker {
                strokePicker
            }
        }
    }

    // MARK: - Subviews
    private var colorPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(MarkupColorPalette.colors.enumerated()), id: \.offset) { _, color in
                    Circle()
                        .fill(color)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .onTapGesture {
                            selectedColor = color
                            showingColorPicker = false
                        }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }

    private var strokePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(MarkupStrokeWidth.options.enumerated()), id: \.offset) { _, width in
                    RoundedRectangle(cornerRadius: width / 2)
                        .fill(Color.primary)
                        .frame(width: 28, height: width)
                        .onTapGesture {
                            strokeWidth = width
                            showingStrokePicker = false
                        }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }
} 