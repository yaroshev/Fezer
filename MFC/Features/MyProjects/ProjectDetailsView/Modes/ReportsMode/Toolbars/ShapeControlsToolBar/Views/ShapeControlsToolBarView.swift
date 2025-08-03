import SwiftUI

/// Horizontal toolbar providing annotation styling controls (placeholder UI).
/// Anchored to bottomLeading when Mark-Up mode is active.
/// Implements MVVM: internal presentation state lives in `ShapeControlsToolBarViewModel` while broader
/// context (collapsed state, offsets, expanded control) is driven by `ReportsModeViewModel`.
struct ShapeControlsToolBarView: View {
    // Parent view model controlling Reports mode
    @ObservedObject var reportsVM: ReportsModeViewModel
    // Dedicated toolbar view model
    @StateObject private var viewModel = ShapeControlsToolBarViewModel()

    var body: some View {
        HStack(spacing: 0) {
                // Undo
                ToolbarIconButton(systemName: "arrow.uturn.backward", color: .blue, size: 18) {
                    UndoRedoManager.shared.undo()
                }
                Spacer().frame(width: 2)
                // Redo
                ToolbarIconButton(systemName: "arrow.uturn.forward", color: .blue, size: 18) {
                    UndoRedoManager.shared.redo()
                }
                // Thin line
                DividerView()
                // More space before border/fill/opacity group
                Spacer().frame(width: 12)
                // Border
                ToolbarIconButton(systemName: "square.dashed", color: .blue, size: 18, background: .white) {
                    viewModel.toggleBorderCard()
                }
                .overlay(alignment: .bottom) {
                    if viewModel.showBorderCard {
                        ControlCard {
                            BorderControlsCard()
                                .environmentObject(viewModel)
                        }
                        .offset(y: -54) // gap above toolbar
                        .transition(.move(edge: .bottom))
                    }
                }
                Spacer().frame(width: 8)
                // Fill
                ToolbarIconButton(systemName: "paintbrush", color: .green, size: 18, background: .white) {
                    viewModel.toggleFillCard()
                }
                .overlay(alignment: .bottom) {
                    if viewModel.showFillCard {
                        ControlCard {
                            FillControlsCard()
                                .environmentObject(viewModel)
                        }
                        .offset(y: -54)
                        .transition(.move(edge: .bottom))
                    }
                }
                Spacer().frame(width: 8)
                // Opacity
                ToolbarIconButton(systemName: "circle.lefthalf.filled", color: .purple, size: 18, background: .white) {
                    viewModel.toggleOpacityCard()
                }
                .overlay(alignment: .bottom) {
                    if viewModel.showOpacityCard {
                        ControlCard {
                            OpacitySliderCard(opacity: Binding(get: {
                                viewModel.currentStyle.opacity
                            }, set: { newVal in
                                viewModel.setOpacity(newVal)
                            }))
                        }
                        .offset(y: -54)
                        .transition(.move(edge: .bottom))
                    }
                }
                Spacer().frame(width: 12)
                // Thin line
                DividerView()
                // Delete
                ToolbarIconButton(systemName: "trash", color: .red, size: 20) {
                    viewModel.deleteSelectedShape()
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                BlurView(style: .systemMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            )
            .shadow(radius: 8)
            .animation(.easeInOut(duration: 0.25), value: reportsVM.controlsCollapsed)
            .animation(.easeInOut(duration: 0.25), value: viewModel.showBorderCard)
            .animation(.easeInOut(duration: 0.25), value: viewModel.showFillCard)
            .animation(.easeInOut(duration: 0.25), value: viewModel.showOpacityCard)
            // Color pickers
    }
}


