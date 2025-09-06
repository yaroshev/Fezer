import SwiftUI
import PDFKit

/// ViewModel driving the list of report drafts.
final class ReportsListViewModel: ObservableObject {
    private let projectId: UUID
    private let repository: ReportRepository

    init(projectId: UUID, repository: ReportRepository = LocalDraftStore.shared) {
        self.projectId = projectId
        self.repository = repository
    }
    // All unsent drafts for the current project.
    @Published var drafts: [ReportDraft] = []

    // Selected draft for inline review.
    @Published var draftInReview: ReportDraft? = nil

    // Recipients (placeholder – UI only for now)
    @Published var recipients: [ReportRecipient] = []
    @Published var showRecipientsSheet: Bool = false

    // Stub: load drafts (real data wiring to be added later)
    func loadDrafts() async {
        await MainActor.run { drafts = repository.drafts(for: projectId) }
    }

    func submitAllDrafts() {
        // TODO: Submit logic
    }
}

struct ReportsListSheet: View {
    let projectId: UUID
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    @StateObject private var viewModel: ReportsListViewModel

    init(projectId: UUID) {
        self.projectId = projectId
        _viewModel = StateObject(wrappedValue: ReportsListViewModel(projectId: projectId))
    }

    var body: some View {
        NavigationView {
            Group {
                if viewModel.drafts.isEmpty {
                    ContentUnavailableView("No Drafts", systemImage: "tray")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(viewModel.drafts) { draft in
                                let firstBP = detailsViewModel.blueprints.first(where: { $0.id == draft.pageIds.first })
                                ReportDraftCard(
                                    draft: draft,
                                    firstPage: firstBP,
                                    pagesCount: draft.pageIds.count,
                                    annotationsCount: draft.annotations.count,
                                    onTap: {
                                        viewModel.draftInReview = draft
                                    }
                                )
                                .padding(.horizontal, 16)
                            }
                        }
                        .padding(.top, 16)
                    }
                }
            }
            .navigationTitle("Drafts")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button("Recipients") { viewModel.showRecipientsSheet = true }
                        .disabled(viewModel.drafts.isEmpty)
                    Button("Submit All") { viewModel.submitAllDrafts() }
                        .disabled(viewModel.drafts.isEmpty)
                }
            }
            .sheet(item: $viewModel.draftInReview) { draft in
                ReportDraftReviewSheet(draft: draft)
                    .environmentObject(detailsViewModel)
            }
            .sheet(isPresented: $viewModel.showRecipientsSheet) {
                RecipientsPickerSheet(recipients: $viewModel.recipients)
            }
            .task { await viewModel.loadDrafts() }
        }
    }
}

// MARK: - Draft Card
private struct ReportDraftCard: View {
    let draft: ReportDraft
    let firstPage: Blueprint?
    let pagesCount: Int
    let annotationsCount: Int
    let onTap: () -> Void

    @State private var thumbnail: Image? = nil
    @State private var isLoading = false
    private let blueprintService = BlueprintService()

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                thumbnailView
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 4) {
                    Text(draft.title)
                        .font(.headline)
                    Text(draft.type.displayName)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    HStack(spacing: 8) {
                        Label("\(pagesCount)", systemImage: "doc.on.doc")
                        Label("\(annotationsCount)", systemImage: "pencil.and.outline")
                        Text(draft.createdAt, formatter: Self.dateFormatter)
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .task { await loadThumbnail() }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let img = thumbnail {
            img.resizable().scaledToFill()
        } else if isLoading {
            ZStack {
                Color(.systemGray5)
                ProgressView().scaleEffect(0.6)
            }
        } else {
            Color(.systemGray5)
        }
    }

    private func loadThumbnail() async {
        guard thumbnail == nil, !isLoading, let first = firstPage else { return }
        isLoading = true
        do {
            let url = try await blueprintService.getCachedFileURL(for: first)
            if first.isPDF {
                if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                    let img = page.thumbnail(of: CGSize(width: 256, height: 256), for: .cropBox)
                    await MainActor.run { thumbnail = Image(uiImage: img) }
                }
            } else {
                let data: Data
                if url.isFileURL {
                    data = try Data(contentsOf: url)
                } else {
                    let (remoteData, _) = try await URLSession.shared.data(from: url)
                    data = remoteData
                }
                if let ui = UIImage(data: data) {
                    await MainActor.run { thumbnail = Image(uiImage: ui) }
                }
            }
        } catch {}
        isLoading = false
    }

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        return df
    }()
}

// MARK: - Supporting Sheets & Models
struct RecipientsPickerSheet: View {
    @Binding var recipients: [ReportRecipient]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                ForEach($recipients) { $recipient in
                    Button(action: { recipient.isSelected.toggle() }) {
                        HStack {
                            Text(recipient.name)
                            Spacer()
                            if recipient.isSelected {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.accentColor)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Recipients")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
    }
}

// Removed local struct; using global ReportDraft

struct ReportRecipient: Identifiable, Hashable {
    let id: UUID
    var name: String
    var isSelected: Bool = false
}

// MARK: - Page Review Thumbnail

private struct PageReviewThumbnail: View {
    let blueprint: Blueprint
    @State private var image: Image? = nil
    @State private var isLoading = false
    private let blueprintService = BlueprintService()

    var body: some View {
        ZStack {
            if let img = image {
                img.resizable().scaledToFill()
            } else if isLoading {
                ProgressView().scaleEffect(0.6)
            } else {
                Color(.secondarySystemBackground)
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard image == nil, !isLoading else { return }
        isLoading = true
        do {
            let url = try await blueprintService.getCachedFileURL(for: blueprint)
            if blueprint.isPDF {
                if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                    let img = page.thumbnail(of: CGSize(width: 512, height: 512), for: .cropBox)
                    await MainActor.run { image = Image(uiImage: img) }
                }
            } else {
                let data = try Data(contentsOf: url)
                if let ui = UIImage(data: data) {
                    await MainActor.run { image = Image(uiImage: ui) }
                }
            }
        } catch {}
        isLoading = false
    }
} 
