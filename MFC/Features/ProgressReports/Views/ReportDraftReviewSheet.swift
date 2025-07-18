import SwiftUI

/// Shows a summary of all annotations in the current draft so the user can review
/// and (in the future) submit them as a batch report. No persistence yet.
struct ReportDraftReviewSheet: View {
    // Two–way binding so parent can reflect edits/deletions if needed
    @Binding var annotations: [ReportAnnotation]
    
    /// Called when the user taps an annotation row
    var onAnnotationTap: (ReportAnnotation) -> Void
    
    /// Called when the user presses the Submit button
    var onSubmit: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    private var grouped: [(UUID?, [ReportAnnotation])] {
        Dictionary(grouping: annotations, by: { $0.blueprintId }).sorted { (lhs, rhs) in
            (lhs.key?.uuidString ?? "") < (rhs.key?.uuidString ?? "")
        }
    }
    
    var body: some View {
        NavigationView {
            List {
                if annotations.isEmpty {
                    Text("No annotations to submit yet.")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(grouped.indices, id: \.self) { index in
                        let blueprintId = grouped[index].0
                        let anns = grouped[index].1
                        Section(header: headerView(for: blueprintId)) {
                            ForEach(anns) { anno in
                                Button {
                                    onAnnotationTap(anno)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(anno.title.isEmpty ? "Untitled Annotation" : anno.title)
                                            .font(.headline)
                                        Text(anno.tool.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            // Remove default separators for a cleaner card-like look
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Report Draft")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Submit") {
                        onSubmit()
                    }
                    .disabled(annotations.isEmpty)
                }
            }
        }
    }
    
    // MARK: - Blueprint header thumbnail placeholder
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    @ViewBuilder
    private func headerView(for blueprintId: UUID?) -> some View {
        // Attempt to resolve blueprint metadata from the current project context.
        if let id = blueprintId,
           let blueprint = detailsViewModel.blueprints.first(where: { $0.id == id }) {
            HStack(alignment: .center, spacing: 12) {
                BlueprintThumbnailView(blueprint: blueprint)
                    .environmentObject(detailsViewModel)
                Text(blueprint.displayName)
                    .font(.headline)
            }
            .padding(.vertical, 4)
        } else {
            // Fallback when blueprint metadata is unavailable
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.secondary.opacity(0.08))
                    .frame(width: 60, height: 40)
                    .overlay(
                        Image(systemName: "questionmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.secondary)
                    )
                Text("Unknown Blueprint")
                    .font(.headline)
            }
            .padding(.vertical, 4)
        }
    }
}
