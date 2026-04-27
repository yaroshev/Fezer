import SwiftUI

/// Full-screen sheet listing every clipboard page with bulk-select & delete.
struct ClipboardPagesManagerSheet: View {
    @ObservedObject var store: ScratchpadStore
    var onSelectPage: (Int) -> Void
    var onRenamePage: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var isEditing = false
    @State private var selectedIds: Set<UUID> = []
    @State private var lastTappedIdForRange: UUID?
    @State private var confirmDelete = false

    private var indexedPages: [(offset: Int, element: ScratchpadPage)] {
        Array(store.pages.enumerated())
    }
    private var myPages: [(offset: Int, element: ScratchpadPage)] {
        indexedPages.filter { !$0.element.isShared }
    }
    private var sharedPages: [(offset: Int, element: ScratchpadPage)] {
        indexedPages.filter { $0.element.isShared }
    }
    private var hasShared: Bool { !sharedPages.isEmpty }

    /// Indices selected for deletion (mapped from selected page IDs).
    private var selectedIndices: Set<Int> {
        Set(indexedPages.filter { selectedIds.contains($0.element.id) && !$0.element.isShared }.map(\.offset))
    }

    var body: some View {
        NavigationStack {
            List {
                if isEditing {
                    Section {
                        Text("Long-press for range selection")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                if hasShared {
                    Section("My Notes") {
                        ForEach(myPages, id: \.element.id) { idx, page in
                            pageRow(idx: idx, page: page, showSharedIcon: false)
                        }
                    }
                    Section("Shared with me") {
                        ForEach(sharedPages, id: \.element.id) { idx, page in
                            pageRow(idx: idx, page: page, showSharedIcon: true)
                        }
                    }
                } else {
                    ForEach(myPages, id: \.element.id) { idx, page in
                        pageRow(idx: idx, page: page, showSharedIcon: false)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if isEditing {
                        Button("Done") {
                            withAnimation { isEditing = false }
                            selectedIds.removeAll()
                            lastTappedIdForRange = nil
                        }
                    } else {
                        Button("Done") { dismiss() }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !isEditing {
                        Button("Select") {
                            lastTappedIdForRange = nil
                            withAnimation { isEditing = true }
                        }
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    if isEditing {
                        HStack {
                            Button("Select All") {
                                selectedIds = Set(store.pages.filter { !$0.isShared }.map(\.id))
                                lastTappedIdForRange = nil
                            }
                            Spacer()
                            Button(role: .destructive) {
                                confirmDelete = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .disabled(selectedIds.isEmpty)
                        }
                    }
                }
            }
            .confirmationDialog(
                "Delete \(selectedIds.count) page\(selectedIds.count == 1 ? "" : "s")?",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.deletePages(at: selectedIndices)
                    selectedIds.removeAll()
                    lastTappedIdForRange = nil
                    if store.pages.count <= 1 {
                        isEditing = false
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently remove the selected pages.")
            }
        }
    }

    @ViewBuilder
    private func pageRow(idx: Int, page: ScratchpadPage, showSharedIcon: Bool) -> some View {
        let isActive = idx == store.activePageIndex
        if isEditing, !page.isShared {
            InventorySelectionRow(
                isSelected: selectedIds.contains(page.id),
                accentColor: Color.accentColor,
                onToggle: {
                    toggleSelection(page.id)
                    lastTappedIdForRange = page.id
                },
                onLongPress: { performRangeSelect(to: page.id) },
                content: {
                    pageRowMainContent(
                        idx: idx,
                        page: page,
                        isActive: isActive,
                        showSharedIcon: showSharedIcon
                    )
                }
            )
            .swipeActions(edge: .trailing, allowsFullSwipe: false) { pageRowSwipeActions(idx: idx, page: page) }
        } else if isEditing, page.isShared {
            HStack(spacing: 14) {
                Image(systemName: "circle")
                    .font(.title2)
                    .foregroundStyle(Color(.tertiaryLabel))
                    .frame(width: 44, height: 44)
                pageRowMainContent(
                    idx: idx,
                    page: page,
                    isActive: isActive,
                    showSharedIcon: showSharedIcon
                )
            }
        } else {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onSelectPage(idx)
                dismiss()
            } label: {
                pageRowMainContent(
                    idx: idx,
                    page: page,
                    isActive: isActive,
                    showSharedIcon: showSharedIcon
                )
            }
            .buttonStyle(.plain)
            .swipeActions(edge: .trailing, allowsFullSwipe: false) { pageRowSwipeActions(idx: idx, page: page) }
        }
    }

    @ViewBuilder
    private func pageRowMainContent(
        idx: Int,
        page: ScratchpadPage,
        isActive: Bool,
        showSharedIcon: Bool
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: showSharedIcon ? "person.2.fill" : "doc.text")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(showSharedIcon ? .purple : .secondary)
                .frame(width: 24, alignment: .center)
            VStack(alignment: .leading, spacing: 2) {
                Text(page.displayTitle(pageNumber: idx + 1))
                    .font(.body.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if !page.canEdit {
                    Text("View only")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if isActive, !isEditing {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func pageRowSwipeActions(idx: Int, page: ScratchpadPage) -> some View {
        if !isEditing, page.isShared, page.remoteId != nil {
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                Task { await store.removeSharedPageFromClipboard(at: idx) }
            } label: {
                Label("Remove", systemImage: "rectangle.portrait.and.arrow.right")
            }
            .tint(.indigo)
        }
        if !isEditing, !page.isShared {
            Button(role: .destructive) {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                store.deletePage(at: idx)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        if !isEditing, page.canEdit {
            Button {
                onRenamePage(idx)
            } label: {
                Label("Rename", systemImage: "pencil")
            }
            .tint(.orange)
        }
    }

    private func performRangeSelect(to targetId: UUID) {
        let ordered = myPages.map(\.element)
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetId }) else { return }
        let lastIndex = lastTappedIdForRange.flatMap { lid in
            ordered.firstIndex(where: { $0.id == lid })
        } ?? 0
        let startIndex = min(lastIndex, targetIndex)
        let endIndex = max(lastIndex, targetIndex)
        let rangeIds = Set(ordered[startIndex...endIndex].map(\.id))
        selectedIds.formUnion(rangeIds)
        lastTappedIdForRange = targetId
    }

    private func toggleSelection(_ id: UUID) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }
}
