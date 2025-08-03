import SwiftUI
import PDFKit

struct ReportDraftReviewSheet: View {
    let draft: ReportDraft
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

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
                            Label("Delete Draft", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            // Placeholder submit logic – replace with real upload later
                            print("Submit draft")
                            dismiss()
                        } label: {
                            Label("Submit Draft", systemImage: "paperplane")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(20)
            }
            .navigationTitle("Review Draft")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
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
            // TODO: annotations list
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