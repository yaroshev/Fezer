import SwiftUI

struct PagesGrid: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    let addAction: () -> Void
    let selectedPhase: ProjectPhase?
    private let cardWidth: CGFloat = 120
    private let cardHeight: CGFloat = 80
    private let spacing: CGFloat = 16
    
    @State private var showingMoveSheet = false
    @State private var blueprintToMove: Blueprint? = nil

    var body: some View {
        let items = viewModel.blueprints
            .filter { blueprint in
                if let selectedPhase = selectedPhase {
                    return blueprint.phaseId == selectedPhase.id
                } else {
                    return true // Show all blueprints when no phase is selected
                }
            }
            .map { bp in
                PagesDisplayModel(id: bp.id, blueprint: bp, isSelected: viewModel.currentBlueprint?.id == bp.id)
            }
            .sorted { $0.blueprint.displayName.localizedCaseInsensitiveCompare($1.blueprint.displayName) == .orderedAscending }

        VStack(spacing: 0) {
            if items.isEmpty {
                ContentUnavailableView(
                    selectedPhase != nil ? "No Pages in \(selectedPhase!.name)" : "No Pages",
                    systemImage: "square.stack.3d.up.slash"
                )
                .padding(.vertical, 32)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(cardWidth), spacing: spacing), count: 3),
                        spacing: spacing
                    ) {
                        ForEach(items) { display in
                            PagesCard(model: display, cardWidth: cardWidth) {
                                // Switch to the selected file and activate markup mode
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    viewModel.switchToLayer(display.blueprint)
                                }
                                // Switch to markup mode to show the file
                                withAnimation { viewModel.modeManager.activeMode = .markup }
                            } longPressAction: {
                                viewModel.presentRevisionGallery(for: display.blueprint)
                            } onMove: {
                                blueprintToMove = display.blueprint
                                showingMoveSheet = true
                            }
                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
                }
            }

            // Add button at the bottom
            AddPageButton(width: cardWidth, action: addAction)
        }
        .sheet(isPresented: $showingMoveSheet) {
            if let blueprint = blueprintToMove {
                MovePageSheet(blueprint: blueprint)
                    .environmentObject(viewModel)
            }
        }
    }
} 