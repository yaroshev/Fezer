import SwiftUI

/// Top toolbar for report markup mode showing undo/redo, color and stroke selectors, and hand/draw toggle.
struct TopReportToolbar: View {
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var opacity: Double
    @Binding var isDrawingEnabled: Bool
    var isShapeSelected: Bool = false
    // Shape edit mode flag and fill toggle
    var isShapeEditMode: Bool = false
    var isFilled: Bool = false
    var onToggleFill: () -> Void = {}
    // New callbacks for editing lifecycle
    var deleteAction: () -> Void = {}
    var exitEditModeAction: () -> Void = {}

    let undoAction: () -> Void
    let redoAction: () -> Void
    // NEW: callbacks for navigation and extra actions
    let closeAction: () -> Void
    let onNewDraft: () -> Void
    let onShowDrafts: () -> Void
    // No report type selector anymore

    @State private var showingColorPicker = false
    @State private var showingStrokePicker = false

    var body: some View {
        VStack(spacing: 0) {
            // Main toolbar container with tools centered
            HStack(spacing: 0) {
                // Back button - positioned left
                Button(action: closeAction) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.blue.opacity(0.8))
                        )
                }
                .buttonStyle(.plain)
                .padding(.leading, 16)

                Spacer()

                // Main toolbar with tools
                HStack(spacing: 16) {
                    Button(action: undoAction) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .buttonStyle(PlainButtonStyle())

                    Button(action: redoAction) {
                        Image(systemName: "arrow.uturn.forward")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.primary)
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
                        ZStack {
                            Circle().fill(Color.clear).frame(width: 36, height: 36)
                            RoundedRectangle(cornerRadius: strokeWidth / 2)
                                .fill(Color.primary)
                                .frame(width: 20, height: strokeWidth)
                        }
                    }
                    .buttonStyle(.plain)

                    // Opacity slider (visible when shape selected)
                    if isShapeSelected {
                        Slider(value: $opacity, in: 0...1, step: 0.1)
                            .frame(width: 80)
                    }

                    // Drawing / Hand tool toggle
                    Button {
                        withAnimation { isDrawingEnabled.toggle() }
                    } label: {
                        Image(systemName: isDrawingEnabled ? "hand.draw" : "hand.point.up.left")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .buttonStyle(.plain)

                    // Fill toggle visible whenever shape selected
                    if isShapeSelected {
                        Button {
                            onToggleFill()
                        } label: {
                            Image(systemName: isFilled ? "paintbrush.fill" : "paintbrush")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(isFilled ? selectedColor : .primary)
                        }
                        .buttonStyle(.plain)

                        // Delete selected shape
                        Button(action: deleteAction) {
                            Image(systemName: "trash")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.plain)

                        // Exit edit mode without deleting
                        Button(action: exitEditModeAction) {
                            Image(systemName: "xmark.circle")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 0, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .clipShape(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 0,
                                bottomLeadingRadius: 16,
                                bottomTrailingRadius: 16,
                                topTrailingRadius: 0
                            )
                        )
                )

                Spacer()

                // Hamburger menu - positioned in the far right corner
                Menu {
                    Button(action: onNewDraft) {
                        Label("New Draft", systemImage: "plus")
                    }
                    Button(action: onShowDrafts) {
                        Label("Drafts", systemImage: "doc.on.doc")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.blue.opacity(0.8))
                        )
                }
                .menuStyle(.automatic)
                .padding(.trailing, 16)
            }
            .frame(maxWidth: .infinity) // Use full width

            // Color and stroke pickers below the main toolbar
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
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .frame(width: 280) // Match main toolbar width
        .frame(maxWidth: .infinity, alignment: .center) // Center horizontally
    }

    private var strokePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(MarkupStrokeWidth.options.enumerated()), id: \.offset) { _, width in
                    Button {
                        strokeWidth = width
                        showingStrokePicker = false
                    } label: {
                        ZStack {
                            Circle().fill(Color.clear).frame(width: 36, height: 36)
                            RoundedRectangle(cornerRadius: width / 2)
                                .fill(Color.primary)
                                .frame(width: 20, height: width)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .frame(width: 280) // Match main toolbar width
        .frame(maxWidth: .infinity, alignment: .center) // Center horizontally
    }
} 