import SwiftUI
import PDFKit

struct ReportDraftReviewSheet: View {
    let draft: ReportDraft
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    // Annotation detail presentation
    @State private var activeAnnotation: AnnotationModel? = nil

    private var pages: [Blueprint] {
        draft.pageIds.compactMap { id in
            detailsViewModel.blueprints.first(where: { $0.id == id })
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    ForEach(pages, id: \.id) { page in
                        pageSection(for: page)
                    }

                    // --- Actions ---
                    HStack(spacing: 16) {
                        Button(role: .destructive) {
                            try? LocalDraftStore.shared.delete(id: draft.id, projectId: draft.projectId)
                            dismiss()
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            // Place-holder submit logic – replace with real upload later
                            print("Submit draft")
                            dismiss()
                        } label: {
                            Label("Submit", systemImage: "paperplane")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            // Set current draft and reload canvas, then close this sheet
                            DraftManager.shared.currentDraft = draft
                            NotificationCenter.default.post(name: NotificationNames.draftReloaded, object: nil)
                            dismiss()
                        } label: {
                            Label("Edit", systemImage: "pencil")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(20)
            }
            .navigationTitle("Review Draft")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .sheet(item: $activeAnnotation) { annotation in
                AnnotationSheet(annotation: annotation)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(draft.title).font(.title2).bold()
            Text(draft.type.displayName).font(.subheadline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func pageSection(for page: Blueprint) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PageReviewThumbnail(blueprint: page)
                .frame(height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            // Annotation list
            let annotations = draft.annotations.filter { $0.pageId == page.id || $0.pageId == nil }
            if annotations.isEmpty {
                Text("No annotations")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(annotations, id: \.id) { annotation in
                    Button {
                        activeAnnotation = annotation
                    } label: {
                        HStack {
                            Image(systemName: "doc.text")
                            VStack(alignment: .leading) {
                                Text(annotation.title ?? "Annotation")
                                    .font(.subheadline)
                                if let desc = annotation.description, !desc.isEmpty {
                                    Text(desc)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding(8)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct PageReviewThumbnail: View {
    let blueprint: Blueprint
    @State private var image: Image? = nil
    @State private var isLoading = false
    private let blueprintService = BlueprintService()

    var body: some View {
        ZStack {
            if let img = image { img.resizable().scaledToFill() }
            else if isLoading { ProgressView().scaleEffect(0.6) }
            else { Color(.secondarySystemBackground) }
        }
        .task { await load() }
    }

    private func load() async {
        guard image == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let url = try await blueprintService.getCachedFileURL(for: blueprint)
            if blueprint.isPDF, let doc = PDFDocument(url: url), let pg = doc.page(at: 0) {
                let img = pg.thumbnail(of: CGSize(width: 512, height: 512), for: .cropBox)
                await MainActor.run { image = Image(uiImage: img) }
            } else {
                let data = try Data(contentsOf: url)
                if let ui = UIImage(data: data) {
                    await MainActor.run { image = Image(uiImage: ui) }
                }
            }
        } catch {}
    }
} 