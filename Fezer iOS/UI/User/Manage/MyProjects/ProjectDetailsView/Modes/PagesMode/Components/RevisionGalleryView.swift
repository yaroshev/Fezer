import SwiftUI

struct RevisionGalleryView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    @Environment(\.dismiss) private var dismiss
    private let thumbnailWidth: CGFloat = 100
    @State private var blueprintToDelete: Blueprint? = nil
    @State private var showDeleteAlert = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(viewModel.galleryBlueprints) { bp in
                            PagesCard(
                                model: PagesDisplayModel(id: bp.id, blueprint: bp, isSelected: viewModel.currentBlueprint?.id == bp.id),
                                cardWidth: thumbnailWidth
                            ) {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    viewModel.switchToLayer(bp)
                                }
                                UISelectionFeedbackGenerator().selectionChanged()
                                dismiss()
                            }
                            .id(bp.id)
                            .contextMenu {
                                Button(role: .destructive) {
                                    blueprintToDelete = bp
                                    showDeleteAlert = true
                                } label: {
                                    Label("Delete Revision", systemImage: "trash")
                                }
                            }
                        }
                        AddPageButton(width: thumbnailWidth) {
                            dismiss()
                            // open importer to add new revision
                            Task { viewModel.modeManager.activeMode = .pages } // reopen pages mode; importer will show from sidebar
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, 8)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 32)
                }
                .onAppear {
                    // Scroll to selected revision on appear
                    if let selected = viewModel.currentBlueprint?.id {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation(.easeInOut(duration: 0.4)) {
                                scrollProxy.scrollTo(selected, anchor: .center)
                            }
                        }
                    }
                }
            }
            .background(Color(.systemBackground))
            .navigationTitle("Revisions")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Delete Revision?", isPresented: $showDeleteAlert, presenting: blueprintToDelete) { blueprint in
                Button("Delete", role: .destructive) {
                    Task {
                        await viewModel.deleteBlueprint(blueprint)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { blueprint in
                Text("Are you sure you want to delete this revision? This action cannot be undone.")
            }
        }
    }
} 