import SwiftUI
import PDFKit

/// Sheet for creating a new report draft.
/// Provides fields for basic metadata and a page picker scoped to the current phase.
struct CreateNewReportSheet: View {
    let projectId: UUID
    let repository: ReportRepository
    let onComplete: (ReportDraft) -> Void

    // MARK: - Environment
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    // MARK: - Local UI State
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var type: ReportType = .progress
    @State private var selectedPageIds: Set<UUID> = []

    private let gridColumns = Array(repeating: GridItem(.fixed(100), spacing: 12), count: 3)

    public var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // --- Details Section ---
                    Group {
                        TextField("Title", text: $title)
                            .textFieldStyle(.roundedBorder)

                        TextEditor(text: $description)
                            .frame(minHeight: 90)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.secondary.opacity(0.25))
                            )
                            .padding(.top, -4) // tighten spacing with title field

                        Picker("Type", selection: $type) {
                            ForEach(ReportType.allCases, id: \.self) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    // --- Pages Section ---
                    Group {
                        Text("Select Pages (Current Phase)")
                            .font(.headline)
                            .padding(.bottom, 4)

                        let pages = filteredBlueprints
                        if pages.isEmpty {
                            ContentUnavailableView("No Pages in Current Phase", systemImage: "square.stack.3d.up.slash")
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .padding(.vertical, 16)
                        } else {
                            LazyVGrid(columns: gridColumns, spacing: 12) {
                                ForEach(pages, id: \.id) { blueprint in
                                    PageThumbnail(
                                        blueprint: blueprint,
                                        isSelected: selectedPageIds.contains(blueprint.id)
                                    ) {
                                        toggleSelection(for: blueprint.id)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Create Report")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let draft = ReportDraft(
                            projectId: projectId,
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                            type: type,
                            pageIds: Array(selectedPageIds)
                        )
                        try? repository.save(draft)
                        DraftManager.shared.currentDraft = draft
                        NotificationCenter.default.post(name: NotificationNames.draftReloaded, object: nil)
                        if let first = draft.pageIds.first {
                            NotificationCenter.default.post(name: NotificationNames.blueprintPageChanged, object: nil, userInfo: ["pageId": first])
                        }
                        onComplete(draft)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || selectedPageIds.isEmpty)
                }
            }
        }
    }

    // MARK: - Helpers
    private var filteredBlueprints: [Blueprint] {
        detailsViewModel.blueprints.filter { bp in
            if let phase = detailsViewModel.selectedPhase {
                return bp.phaseId == phase.id
            } else {
                return true
            }
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func toggleSelection(for id: UUID) {
        if selectedPageIds.contains(id) {
            selectedPageIds.remove(id)
        } else {
            selectedPageIds.insert(id)
        }
    }
}

// (Removed local ReportType enum — now global)

/// Single page thumbnail used in the selection grid.
private struct PageThumbnail: View {
    let blueprint: Blueprint
    let isSelected: Bool
    let action: () -> Void

    @State private var thumbnail: Image? = nil
    @State private var isLoading = false
    private let blueprintService = BlueprintService()

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                thumbnailView
                    .frame(width: 100, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentColor)
                        .padding(6)
                        .background(Color.white, in: Circle())
                }
            }
        }
        .buttonStyle(.plain)
        .task { await loadThumbnail() }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let thumb = thumbnail {
            thumb.resizable().scaledToFill()
        } else if isLoading {
            ZStack {
                Color(.secondarySystemBackground)
                ProgressView().scaleEffect(0.6)
            }
        } else {
            ZStack {
                Color(.secondarySystemBackground)
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func loadThumbnail() async {
        guard thumbnail == nil, !isLoading else { return }
        isLoading = true
        do {
            let url = try await blueprintService.getCachedFileURL(for: blueprint)
            if blueprint.isPDF {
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
        } catch {
            // Error ignored – placeholder will show
        }
        isLoading = false
    }
}
