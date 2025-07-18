import SwiftUI
import PDFKit

/// Grid picker allowing the user to choose one or more blueprint pages that
/// belong to the current report.
struct ReportPagePickerView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    @Binding var isPresented: Bool
    @Binding var selectedIds: Set<UUID>

    // Layout constants
    private let cardWidth: CGFloat = 120
    private let cardHeight: CGFloat = 80
    private let cornerRadius: CGFloat = 8
    private let spacing: CGFloat = 16

    // Thumbnail cache
    @State private var thumbnails: [UUID: Image] = [:]
    @State private var loadingIds: Set<UUID> = []

    private let blueprintService = BlueprintService()

    var body: some View {
        VStack(spacing: 0) {
            header
            if viewModel.blueprints.isEmpty {
                ContentUnavailableView("No Pages", systemImage: "square.stack.3d.up.slash")
                    .padding(40)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(cardWidth), spacing: spacing), count: 3), spacing: spacing) {
                        ForEach(viewModel.blueprints) { blueprint in
                            blueprintCard(for: blueprint)
                        }
                    }
                    .padding()
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: – Sub-views
    private var header: some View {
        HStack {
            Text("Select Pages")
                .font(.headline)
            Spacer()
            Button("Done") { withAnimation { isPresented = false } }
                .font(.subheadline.bold())
        }
        .padding()
        .background(.ultraThinMaterial)
    }

    private func blueprintCard(for bp: Blueprint) -> some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    if let img = thumbnails[bp.id] {
                        img
                            .resizable()
                            .scaledToFill()
                            .frame(width: cardWidth, height: cardHeight)
                            .clipped()
                    } else {
                        Color.secondary.opacity(0.1)
                    }
                }
                .frame(width: cardWidth, height: cardHeight)
                .cornerRadius(cornerRadius)
                if selectedIds.contains(bp.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentColor)
                        .padding(4)
                }
            }
            Text(bp.displayName)
                .font(.caption)
                .multilineTextAlignment(.center)
                .frame(maxWidth: cardWidth)
        }
        .onTapGesture { toggleSelection(for: bp.id) }
        .task { await loadThumbnail(for: bp) }
    }

    private func toggleSelection(for id: UUID) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }

    // MARK: – Thumbnail helper
    private func loadThumbnail(for bp: Blueprint) async {
        guard thumbnails[bp.id] == nil, !loadingIds.contains(bp.id) else { return }
        loadingIds.insert(bp.id)
        defer { loadingIds.remove(bp.id) }
        do {
            let url = try await blueprintService.getCachedFileURL(for: bp)
            if bp.isPDF {
                if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                    let imgSize = CGSize(width: 256, height: 256)
                    let uiImg = page.thumbnail(of: imgSize, for: .cropBox)
                    await MainActor.run { thumbnails[bp.id] = Image(uiImage: uiImg) }
                }
            } else {
                let data: Data
                if url.isFileURL {
                    data = try Data(contentsOf: url)
                } else {
                    let (remote, _) = try await URLSession.shared.data(from: url)
                    data = remote
                }
                if let ui = UIImage(data: data) {
                    await MainActor.run { thumbnails[bp.id] = Image(uiImage: ui) }
                }
            }
        } catch {
            // ignore errors; placeholder already shown
        }
    }
} 