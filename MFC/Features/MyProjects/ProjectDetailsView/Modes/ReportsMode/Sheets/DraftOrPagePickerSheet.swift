
import SwiftUI

/// Sheet that behaves in dual mode:
/// 1. If no draft selected – shows list of existing drafts + new-report button.
/// 2. If a draft is active – shows page thumbnails for quick navigation.
struct DraftOrPagePickerSheet: View {
    enum Mode { case draftSelect, pageSelect }

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode

    private let projectId: UUID
    private let repository: ReportRepository
    @State private var drafts: [ReportDraft] = []

    init(projectId: UUID, repository: ReportRepository = LocalDraftStore.shared) {
        self.projectId = projectId
        self.repository = repository
        if DraftManager.shared.currentDraft == nil {
            _mode = State(initialValue: .draftSelect)
        } else {
            _mode = State(initialValue: .pageSelect)
        }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .onAppear { drafts = repository.drafts(for: projectId) }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .draftSelect:
            List {
                ForEach(drafts) { draft in
                    Button {
                        DraftManager.shared.currentDraft = draft
                        mode = .pageSelect
                    } label: {
                        VStack(alignment: .leading) {
                            Text(draft.title).font(.headline)
                            Text(draft.type.displayName).font(.subheadline)
                        }
                    }
                }
                Section {
                    Button {
                        // Delegate to existing create draft sheet via notification
                        NotificationCenter.default.post(name: NotificationNames.openCreateDraft, object: nil)
                        dismiss()
                    } label: {
                        Label("New Report", systemImage: "plus")
                    }
                }
            }
        case .pageSelect:
            if let draft = DraftManager.shared.currentDraft {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(draft.pageIds, id: \.self) { pid in
                            PageThumbnailView(pageId: pid)
                                .onTapGesture {
                                    NotificationCenter.default.post(name: NotificationNames.blueprintPageChanged, object: nil, userInfo: ["pageId": pid])
                                    dismiss()
                                }
                        }
                    }
                    .padding()
                }
            } else {
                Text("No Draft Selected").padding()
            }
        }
    }

    private var title: String {
        mode == .draftSelect ? "Select Report" : "Pages"
    }
}

// Placeholder thumbnail view – replace with real snapshot later
private struct PageThumbnailView: View {
    let pageId: UUID
    var body: some View {
        VStack {
            Rectangle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 80, height: 100)
                .overlay(Text("Pg").foregroundColor(.white))
            Text(pageId.uuidString.prefix(4))
                .font(.caption2)
        }
    }
}

// Notification used to trigger create draft sheet from nested sheet
extension NotificationNames {
    static let openCreateDraft = NSNotification.Name("openCreateDraft")
} 
