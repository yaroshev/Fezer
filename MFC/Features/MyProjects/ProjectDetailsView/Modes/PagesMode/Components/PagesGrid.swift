import SwiftUI

struct PagesGrid: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    let addAction: () -> Void
    private let cardWidth: CGFloat = 120

    var body: some View {
        let items = viewModel.blueprints.map { bp in
            PagesDisplayModel(id: bp.id, blueprint: bp, isSelected: viewModel.currentBlueprint?.id == bp.id)
        }.sorted { $0.blueprint.displayName.localizedCaseInsensitiveCompare($1.blueprint.displayName) == .orderedAscending }

        VStack(spacing: 0) {
            if items.isEmpty {
                ContentUnavailableView("No Pages", systemImage: "square.stack.3d.up.slash")
                    .padding(.vertical, 32)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .trailing, spacing: 12) {
                        ForEach(items) { display in
                            PagesCard(model: display, cardWidth: cardWidth) {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    viewModel.switchToLayer(display.blueprint)
                                }
                                withAnimation { viewModel.modeManager.activeMode = .markup }
                            } longPressAction: {
                                viewModel.presentRevisionGallery(for: display.blueprint)
                            }
                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 24)
                }
            }

            // Add button at the bottom
            AddPageButton(width: cardWidth, action: addAction)
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
        }
    }
} 