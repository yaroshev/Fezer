import SwiftUI

private struct InspectionSheetItem: Identifiable, Hashable {
    let id = UUID()
    let tool: Tool
    let template: ToolInspectionTemplate

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: InspectionSheetItem, rhs: InspectionSheetItem) -> Bool { lhs.id == rhs.id }
}

struct MyToolsView: View {
    @Binding var searchText: String
    @Binding var addToolTrigger: Bool
    @Binding var bulkAddTrigger: Bool
    @Binding var toolSelection: (selectedIds: Set<UUID>, tools: [Tool])?

    @ObservedObject var inventory: InventoryScreenViewModel
    var onShareTools: ([Tool]) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme

    @StateObject private var filterState = ToolFilterState(applicableStatuses: Set(ItemStatus.toolRelevant))
    @State private var errorMessage: String?
    @State private var toolsToArchive: [Tool]?
    @State private var scrollPositionToolId: UUID?
    @State private var collapsedSectionKeys: Set<String> = []
    @State private var collapsedCategoryKeys: Set<String> = []

    @State private var isCreating = false
    @State private var pendingToolIds: Set<UUID> = []
    @State private var showFilter = false
    @State private var navigateToStats = false
    @State private var showSectionDeleteConfirm = false
    @State private var sectionToDelete: (title: String, ids: Set<UUID>)?
    @State private var showSingleToolPrint = false
    @State private var toolToPrint: Tool?
    @State private var inspectionSheetItem: InspectionSheetItem?
    @State private var showBundlesSheet = false
    @State private var navigateToScanner = false
    @State private var debouncedToolsReloadTask: Task<Void, Never>?
    @State private var lastTappedIdForRange: UUID?

    private let childRowInsets = EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 16)

    private var isSelecting: Bool { toolSelection != nil }
    private var selectedIds: Set<UUID> { toolSelection?.selectedIds ?? [] }

    // MARK: - Selection Helpers

    private func setSelection(_ ids: Set<UUID>) {
        toolSelection = ids.isEmpty ? nil : (selectedIds: ids, tools: inventory.tools)
    }

    private func exitSelectionMode() {
        toolSelection = nil
        lastTappedIdForRange = nil
    }

    private func enterSelectionMode(selecting id: UUID? = nil) {
        toolSelection = (id.map { [$0] } ?? [], inventory.tools)
        lastTappedIdForRange = id
    }

    private func performRangeSelect(to targetId: UUID) {
        let ordered = displayOrderedTools
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetId }) else { return }
        let lastIndex = lastTappedIdForRange.flatMap { lid in ordered.firstIndex(where: { $0.id == lid }) } ?? 0
        let startIndex = min(lastIndex, targetIndex)
        let endIndex = max(lastIndex, targetIndex)
        let rangeIds = Set(ordered[startIndex...endIndex].map(\.id))
        setSelection(selectedIds.union(rangeIds))
        lastTappedIdForRange = targetId
    }

    // MARK: - Body

    var body: some View {
        Group {
            if filterState.showArchived ? inventory.isLoadingArchivedTools && inventory.archivedTools.isEmpty : inventory.isLoadingTools && inventory.tools.isEmpty {
                InventoryLinearLoadingState(tint: .accentColor)
            } else {
                toolsList
            }
        }
        .onChange(of: searchText) { _, newValue in filterState.searchText = newValue }
        .onChange(of: addToolTrigger) { _, triggered in
            guard triggered else { return }
            Task { await quickCreateTool() }
            addToolTrigger = false
        }
        .task {
            if addToolTrigger, !filterState.showArchived { addToolTrigger = false; await quickCreateTool() }
            if filterState.showArchived {
                await inventory.loadArchivedTools(force: false)
            } else {
                await inventory.loadTools(force: false)
            }
        }
        .onChange(of: filterState.showArchived) { _, showArchived in
            toolSelection = nil
            Task {
                if showArchived { await inventory.loadArchivedTools(force: true) }
                else { await inventory.loadTools(force: true) }
            }
        }
        .toolbar { toolbarContent }
        .refreshable {
            if filterState.showArchived { await inventory.loadArchivedTools(force: true) }
            else { await inventory.loadTools(force: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.toolsInventoryChanged)) { _ in
            debouncedToolsReloadTask?.cancel()
            debouncedToolsReloadTask = Task {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                if filterState.showArchived { await inventory.loadArchivedTools(force: true) }
                else { await inventory.loadTools(force: true) }
            }
        }
        .sheet(isPresented: $showFilter) { filterSheet }
        .sheet(isPresented: $showBundlesSheet) {
            BundlesListSheet(onUpdate: { Task { await inventory.loadTools(force: true) } })
        }
        .navigationDestination(isPresented: $navigateToStats) {
            InventoryStatsView(tools: inventory.tools)
        }
        .navigationDestination(isPresented: $navigateToScanner) {
            if let user = AuthManager.shared.currentUser {
                ScannerView(user: user)
                    .onDisappear { Task { await inventory.loadTools(force: true) } }
            }
        }
        .confirmationDialog("Archive \(toolsToArchive?.count == 1 ? "tool" : "tools")?", isPresented: Binding(
            get: { toolsToArchive != nil },
            set: { if !$0 { toolsToArchive = nil } }
        ), titleVisibility: .visible) {
            ForEach(ToolArchiveReason.allCases) { reason in
                Button(reason.displayName) {
                    if let tools = toolsToArchive {
                        Task { await archiveTools(tools, reason: reason) }
                    }
                    toolsToArchive = nil
                }
            }
            Button("Cancel", role: .cancel) { toolsToArchive = nil }
        } message: {
            Text("Choose a reason for archiving.")
        }
        .sheet(isPresented: $showSingleToolPrint, onDismiss: { toolToPrint = nil }) {
            if let tool = toolToPrint {
                NavigationStack { QRCodesPrintPreviewView(tools: [tool]) }
            }
        }
        .navigationDestination(item: $inspectionSheetItem) { item in
            LogInspectionSheet(tool: item.tool, template: item.template, onSubmitted: {
                inspectionSheetItem = nil
                Task { await inventory.loadTools(force: true) }
            }, onDismiss: { inspectionSheetItem = nil })
        }
        .onChange(of: inventory.tools) { _, newTools in
            guard toolSelection != nil else { return }
            toolSelection = (selectedIds: selectedIds, tools: newTools)
        }
        .confirmationDialog(
            filterState.showArchived ? "Delete all tools in \(sectionToDelete?.title ?? "this section") permanently?" : "Archive all tools in \(sectionToDelete?.title ?? "this section")?",
            isPresented: $showSectionDeleteConfirm,
            titleVisibility: .visible
        ) {
            if filterState.showArchived {
                Button("Delete \(sectionToDelete?.ids.count ?? 0) Tools", role: .destructive) {
                    if let info = sectionToDelete {
                        Task { await hardDeleteSectionTools(info.ids) }
                    }
                    sectionToDelete = nil
                }
            } else {
                Button("Archive \(sectionToDelete?.ids.count ?? 0) Tools", role: .destructive) {
                    if let info = sectionToDelete {
                        let tools = filteredTools.filter { info.ids.contains($0.id) }
                        toolsToArchive = tools
                    }
                    sectionToDelete = nil
                    showSectionDeleteConfirm = false
                }
            }
        } message: {
            Text(filterState.showArchived ? "This cannot be undone." : "Archived tools can be restored or permanently deleted from the Archive.")
        }
        .alert("Error", isPresented: Binding(
            get: { (errorMessage ?? inventory.toolsError) != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? inventory.toolsError ?? "Unknown error")
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if isSelecting {
                Button("Done") { withAnimation { exitSelectionMode() } }
                    .fontWeight(.semibold)
            } else {
                Menu {
                    Button { withAnimation { enterSelectionMode() } } label: {
                        Label("Select", systemImage: "checkmark.circle")
                    }
                    Button { bulkAddTrigger = true } label: {
                        Label("Bulk Add", systemImage: "plus.square.on.square")
                    }
                    Button { showBundlesSheet = true } label: {
                        Label("Bundles", systemImage: "tray.2.fill")
                    }
                    Divider()
                    Button { showFilter = true } label: {
                        Label("Filter & Group", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    Button { navigateToStats = true } label: {
                        Label("Statistics", systemImage: "chart.bar.fill")
                    }
                    Divider()
                    Button {
                        if AuthManager.shared.currentUser != nil { navigateToScanner = true }
                    } label: {
                        Label("Scanner", systemImage: "barcode.viewfinder")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
    }

    // MARK: - List

    private var toolsList: some View {
        List {
            if (filterState.showArchived ? inventory.archivedTools : inventory.tools).isEmpty {
                Section {
                    OrgEmptyState(
                        icon: filterState.showArchived ? "archivebox" : "wrench.and.screwdriver",
                        title: filterState.showArchived ? "No Archived Tools" : "No Tools Yet",
                        message: filterState.showArchived ? "Archived tools will appear here. You can permanently delete them from this view." : "Tap + to add tools and start tracking equipment",
                        action: filterState.showArchived ? nil : { Task { await quickCreateTool() } },
                        actionLabel: filterState.showArchived ? nil : "Add Tool"
                    )
                    .listRowInsets(EdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 16))
                    .listRowBackground(Color(.systemGroupedBackground))
                }
            } else {
                if isSelecting {
                    InventorySelectionHeader(
                        selectedCount: selectedIds.count,
                        totalCount: filteredTools.count,
                        onToggleAll: {
                            let all = Set(filteredTools.map(\.id))
                            setSelection(selectedIds.count == all.count ? [] : all)
                        }
                    )
                }
                organizedSections
                if !filterState.showArchived, inventory.hasMoreTools {
                    InventoryLoadMoreSection(
                        label: "Load more tools",
                        isLoading: inventory.isLoadingMoreTools,
                        onLoadMore: { Task { await inventory.loadMoreTools() } }
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, 80)
        .scrollDismissesKeyboard(.immediately)
        .scrollPosition(id: $scrollPositionToolId, anchor: .top)
    }

    // MARK: - Organized Sections

    @ViewBuilder
    private var organizedSections: some View {
        let manager = InventoryManager.shared
        let filtered = filteredTools

        switch filterState.organizationMode {
        case .ownership:
            let groups = manager.organizeByOwnership(filtered)
            groupedSections(groups: groups, sectionIcon: { $0.companyId == nil ? "person.fill" : "building.2" }, sectionTint: { $0.companyId == nil ? .green : .blue }, showCategorySubgroups: true)
        case .project:
            let groups = manager.organizeByProject(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "building.2" }, sectionTint: { _ in .accentColor }, showCategorySubgroups: true)
        case .category:
            let groups = manager.organizeByCategory(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "folder" }, sectionTint: { _ in .indigo }, showCategorySubgroups: false)
        case .status:
            let groups = manager.organizeByStatus(filtered)
            groupedSections(groups: groups, sectionIcon: { g in g.icon ?? "checkmark.circle" }, sectionTint: { g in statusTint(g) }, showCategorySubgroups: true)
        case .bundle:
            let groups = manager.organizeByBundle(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "tray.2.fill" }, sectionTint: { _ in .teal }, showCategorySubgroups: false)
        }
    }

    private func statusTint(_ group: InventoryGroup<Tool>) -> Color {
        if let raw = group.tint { return ItemStatus(rawValue: group.id)?.color ?? .gray }
        return .gray
    }

    @ViewBuilder
    private func groupedSections(
        groups: [InventoryGroup<Tool>],
        sectionIcon: @escaping (InventoryGroup<Tool>) -> String,
        sectionTint: @escaping (InventoryGroup<Tool>) -> Color,
        showCategorySubgroups: Bool
    ) -> some View {
        let keys = groups.map(sectionKey(for:))
        ForEach(buildSectionClusters(keys: keys, collapsedKeys: collapsedSectionKeys)) { cluster in
            Section {
                ForEach(cluster.groupIndices, id: \.self) { gi in
                    let group = groups[gi]
                    let key = keys[gi]
                    let ids = Set(group.items.map(\.id))

                    CollapsibleSectionHeader(
                        title: group.displayName,
                        count: group.items.count,
                        systemImage: sectionIcon(group),
                        tint: sectionTint(group),
                        isCollapsed: collapsedSectionKeys.contains(key),
                        onToggle: { toggleSection(key) },
                        onDelete: {
                            sectionToDelete = (group.displayName, ids)
                            showSectionDeleteConfirm = true
                        },
                        sectionIds: isSelecting ? ids : nil,
                        onSelectSection: isSelecting ? { setSelection(selectedIds.union(ids)) } : nil,
                        onDeselectSection: isSelecting ? { setSelection(selectedIds.subtracting(ids)) } : nil
                    )

                    if !collapsedSectionKeys.contains(key) {
                        if showCategorySubgroups {
                            categorySubgroupedItems(group.items, parentKey: key)
                        } else {
                            ForEach(group.items) { tool in
                                toolRow(tool).listRowInsets(childRowInsets)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func categorySubgroupedItems(_ tools: [Tool], parentKey: String) -> some View {
        let categoryGroups = Dictionary(grouping: tools) { tool in
            tool.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? tool.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "Uncategorized"
        }
        let categoryNames = categoryGroups.keys.sorted { a, b in
            if a == "Uncategorized" { return false }
            if b == "Uncategorized" { return true }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }

        ForEach(categoryNames, id: \.self) { categoryName in
            let catTools = categoryGroups[categoryName] ?? []
            let catKey = "cat::\(parentKey)::\(categoryName)"

            CollapsibleCategorySubheader(
                title: categoryName,
                count: catTools.count,
                isCollapsed: collapsedCategoryKeys.contains(catKey),
                onToggle: { toggleCategory(catKey) },
                categoryIds: isSelecting ? Set(catTools.map(\.id)) : nil,
                onSelectCategory: isSelecting ? { setSelection(selectedIds.union(Set(catTools.map(\.id)))) } : nil,
                onDeselectCategory: isSelecting ? { setSelection(selectedIds.subtracting(Set(catTools.map(\.id)))) } : nil
            )
            .listRowInsets(childRowInsets)

            if !collapsedCategoryKeys.contains(catKey) {
                ForEach(catTools.sorted(by: InventoryManager.shared.inventorySort)) { tool in
                    toolRow(tool).listRowInsets(childRowInsets)
                }
            }
        }
    }

    // MARK: - Section Helpers

    private func sectionKey(for group: InventoryGroup<Tool>) -> String {
        "\(filterState.organizationMode.rawValue)::\(group.id)"
    }

    private func toggleSection(_ key: String) {
        withAnimation(.snappy) {
            if collapsedSectionKeys.contains(key) { collapsedSectionKeys.remove(key) }
            else { collapsedSectionKeys.insert(key) }
        }
    }

    private func toggleCategory(_ key: String) {
        withAnimation(.snappy) {
            if collapsedCategoryKeys.contains(key) { collapsedCategoryKeys.remove(key) }
            else { collapsedCategoryKeys.insert(key) }
        }
    }

    // MARK: - Row

    @ViewBuilder
    private func toolRow(_ tool: Tool) -> some View {
        if isSelecting {
            InventorySelectionRow(
                isSelected: selectedIds.contains(tool.id),
                accentColor: .accentColor,
                onToggle: {
                    var next = selectedIds
                    if next.contains(tool.id) { next.remove(tool.id) } else { next.insert(tool.id) }
                    setSelection(next)
                    lastTappedIdForRange = tool.id
                },
                onLongPress: { performRangeSelect(to: tool.id) },
                content: { toolRowContent(tool) }
            )
        } else {
            NavigationLink {
                    ToolDetailPagerView(
                    tools: displayOrderedTools,
                    startingId: tool.id,
                    isArchiveMode: filterState.showArchived,
                    onDelete: { removedId in
                        if filterState.showArchived {
                            var next = inventory.archivedTools
                            next.removeAll { $0.id == removedId }
                            inventory.setArchivedTools(next)
                        } else {
                            var next = inventory.tools
                            next.removeAll { $0.id == removedId }
                            if next.isEmpty {
                                scrollPositionToolId = nil
                                var t = Transaction()
                                t.animation = nil
                                withTransaction(t) { inventory.setTools(next) }
                            } else {
                                inventory.setTools(next)
                            }
                        }
                    },
                    onUpdate: { Task {
                        if filterState.showArchived { await inventory.loadArchivedTools(force: true) }
                        else { await inventory.loadTools(force: true) }
                    } }
                )
            } label: {
                toolRowContent(tool, isPending: pendingToolIds.contains(tool.id))
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if filterState.showArchived {
                    Button { Task { await restoreTool(tool) } } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    .tint(.green)
                    Button(role: .destructive) { Task { await hardDeleteTool(tool) } } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .tint(.red)
                } else {
                    Button(role: .destructive) { toolsToArchive = [tool] } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    .tint(.orange)
                }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button { Task { await prepareInspection(for: tool) } } label: {
                    Label("Inspect", systemImage: "checkmark.shield")
                }
                .tint(.accentColor)
            }
            .contextMenu {
                Button { Task { await duplicateTool(tool) } } label: {
                    Label("Duplicate", systemImage: "doc.on.doc")
                }
                Button { onShareTools([tool]) } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button { Task { await prepareInspection(for: tool) } } label: {
                    Label("Inspect", systemImage: "checkmark.shield")
                }
                Button { withAnimation { enterSelectionMode(selecting: tool.id) } } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
                Button { toolToPrint = tool; showSingleToolPrint = true } label: {
                    Label("Print", systemImage: "printer")
                }
                Divider()
                if filterState.showArchived {
                    Button { Task { await restoreTool(tool) } } label: {
                        Label("Restore to Active", systemImage: "arrow.uturn.backward")
                    }
                    Button(role: .destructive) { Task { await hardDeleteTool(tool) } } label: {
                        Label("Delete Permanently", systemImage: "trash")
                    }
                } else {
                    Button(role: .destructive) { toolsToArchive = [tool] } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                }
            }
        }
    }

    private func toolRowContent(_ tool: Tool, isPending: Bool = false) -> some View {
        HStack(spacing: 14) {
            ToolRowAvatar(tool: tool)

            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Circle()
                        .fill(tool.status.color)
                        .frame(width: 7, height: 7)
                    Text(tool.status.displayName)
                        .foregroundStyle(tool.status.color)
                    if let cat = tool.category {
                        Text("·").foregroundStyle(.quaternary)
                        Text(cat).foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
            }

            Spacer(minLength: 8)

            if isPending {
                ProgressView()
                    .controlSize(.small)
            } else if let price = tool.purchasePrice, price > 0 {
                Text(tool.formattedPrice)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .padding(.vertical, 8)
        .opacity(isPending ? 0.85 : 1)
    }

    // MARK: - Filter Sheet

    private var filterSheet: some View {
        NavigationStack {
            List {
                Section("Show") {
                    Button {
                        filterState.showArchived = false
                    } label: {
                        HStack {
                            Label("Active tools", systemImage: "wrench.and.screwdriver")
                            Spacer()
                            if !filterState.showArchived { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                        }
                    }
                    Button {
                        filterState.showArchived = true
                    } label: {
                        HStack {
                            Label("Archived tools", systemImage: "archivebox")
                            Spacer()
                            if filterState.showArchived { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                        }
                    }
                }
                FilterGroupBySection(filterState: filterState)
                FilterStatusSection(filterState: filterState)
            }
            .navigationTitle("Filter & Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { showFilter = false } }
                ToolbarItem(placement: .cancellationAction) { Button("Reset") { filterState.clearFilters() } }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Computed

    private var filteredTools: [Tool] {
        let source = filterState.showArchived ? inventory.archivedTools : inventory.tools
        let filtered = InventoryManager.shared.filterTools(source, with: filterState)
        if filtered.isEmpty, !source.isEmpty {
            return source
        }
        return filtered
    }

    private var displayOrderedTools: [Tool] {
        let manager = InventoryManager.shared
        let filtered = filteredTools
        switch filterState.organizationMode {
        case .ownership:
            return flattenGroupsWithSubcategories(manager.organizeByOwnership(filtered))
        case .project:
            return flattenGroupsWithSubcategories(manager.organizeByProject(filtered))
        case .category:
            return flattenGroups(manager.organizeByCategory(filtered))
        case .status:
            return flattenGroupsWithSubcategories(manager.organizeByStatus(filtered))
        case .bundle:
            return flattenGroups(manager.organizeByBundle(filtered))
        }
    }

    private func flattenGroups(_ groups: [InventoryGroup<Tool>]) -> [Tool] {
        let keys = groups.map(sectionKey(for:))
        return keys.indices.flatMap { i in
            collapsedSectionKeys.contains(keys[i]) ? [] : groups[i].items
        }
    }

    private func flattenGroupsWithSubcategories(_ groups: [InventoryGroup<Tool>]) -> [Tool] {
        let keys = groups.map(sectionKey(for:))
        return keys.indices.flatMap { i -> [Tool] in
            guard !collapsedSectionKeys.contains(keys[i]) else { return [] }
            let tools = groups[i].items
            let categoryGroups = Dictionary(grouping: tools) { tool in
                tool.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? tool.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                    : "Uncategorized"
            }
            let categoryNames = categoryGroups.keys.sorted { a, b in
                if a == "Uncategorized" { return false }
                if b == "Uncategorized" { return true }
                return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
            }
            return categoryNames.flatMap { cat -> [Tool] in
                let catKey = "cat::\(keys[i])::\(cat)"
                guard !collapsedCategoryKeys.contains(catKey) else { return [] }
                return (categoryGroups[cat] ?? []).sorted(by: InventoryManager.shared.inventorySort)
            }
        }
    }

    // MARK: - Data Operations

    private func quickCreateTool() async {
        guard !isCreating else { return }
        isCreating = true
        defer { isCreating = false }

        let placeholderId = UUID()
        let optimistic = Tool(id: placeholderId, name: "New Tool")

        await MainActor.run {
            withAnimation(.snappy(duration: 0.35)) {
                var next = inventory.tools
                next.insert(optimistic, at: 0)
                inventory.setTools(next)
                pendingToolIds.insert(placeholderId)
                scrollPositionToolId = placeholderId
            }
        }

        do {
            let created = try await ToolService.shared.add(optimistic)
            await MainActor.run {
                withAnimation(.snappy(duration: 0.25)) {
                    var next = inventory.tools
                    next.removeAll { $0.id == placeholderId }
                    next.insert(created, at: 0)
                    inventory.setTools(next)
                    pendingToolIds.remove(placeholderId)
                    scrollPositionToolId = created.id
                }
            }
        } catch {
            await MainActor.run {
                withAnimation(.snappy(duration: 0.25)) {
                    var next = inventory.tools
                    next.removeAll { $0.id == placeholderId }
                    inventory.setTools(next)
                    pendingToolIds.remove(placeholderId)
                    errorMessage = "Failed to create tool: \(error.localizedDescription)"
                }
            }
        }
    }

    private func archiveTools(_ tools: [Tool], reason: ToolArchiveReason) async {
        for tool in tools {
            do {
                try await ToolService.shared.archive(tool, reason: reason)
                await MainActor.run {
                    var next = inventory.tools
                    next.removeAll { $0.id == tool.id }
                    let willBeEmpty = next.isEmpty
                    if willBeEmpty {
                        scrollPositionToolId = nil
                        var t = Transaction()
                        t.animation = nil
                        withTransaction(t) { inventory.setTools(next) }
                    } else {
                        inventory.setTools(next)
                    }
                }
            } catch {
                await MainActor.run { errorMessage = "Failed to archive \(tool.name): \(error.localizedDescription)" }
                return
            }
        }
        NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
    }

    private func restoreTool(_ tool: Tool) async {
        do {
            try await ToolService.shared.unarchive(tool)
            await MainActor.run {
                var next = inventory.archivedTools
                next.removeAll { $0.id == tool.id }
                inventory.setArchivedTools(next)
            }
            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
        } catch {
            await MainActor.run { errorMessage = "Failed to restore: \(error.localizedDescription)" }
        }
    }

    private func duplicateTool(_ tool: Tool) async {
        do {
            let newTool = try await ToolService.shared.duplicate(tool)
            await MainActor.run {
                var next = inventory.tools
                next.insert(newTool, at: 0)
                inventory.setTools(next)
                scrollPositionToolId = newTool.id
            }
            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
        } catch {
            await MainActor.run { errorMessage = "Failed to duplicate: \(error.localizedDescription)" }
        }
    }

    private func hardDeleteTool(_ tool: Tool) async {
        do {
            try await ToolService.shared.delete(tool)
            await MainActor.run {
                var next = inventory.archivedTools
                next.removeAll { $0.id == tool.id }
                inventory.setArchivedTools(next)
            }
        } catch {
            await MainActor.run { errorMessage = "Failed to delete: \(error.localizedDescription)" }
        }
    }

    private func hardDeleteSectionTools(_ toolIds: Set<UUID>) async {
        for id in toolIds {
            guard let tool = inventory.archivedTools.first(where: { $0.id == id }) else { continue }
            do {
                try await ToolService.shared.delete(tool)
                await MainActor.run {
                    var next = inventory.archivedTools
                    next.removeAll { $0.id == id }
                    inventory.setArchivedTools(next)
                }
            } catch {
                errorMessage = "Failed to delete \(tool.name): \(error.localizedDescription)"
                break
            }
        }
    }

    private func prepareInspection(for tool: Tool) async {
        do {
            let template = try await ToolInspectionService.shared.fetchOrCreateDefaultTemplate(forTool: tool.id, toolName: tool.name)
            await MainActor.run { inspectionSheetItem = InspectionSheetItem(tool: tool, template: template) }
        } catch {
            await MainActor.run { errorMessage = "Failed to prepare inspection: \(error.localizedDescription)" }
        }
    }

}

// MARK: - Tool Row Avatar

private struct ToolRowAvatar: View {
    let tool: Tool

    @State private var image: UIImage?
    @State private var isLoading = false
    @State private var didFail = false

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isLoading {
                placeholder.overlay(ProgressView().controlSize(.small))
            } else {
                placeholder
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .task(id: tool.imageUrl) {
            guard let urlString = tool.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !urlString.isEmpty else {
                image = nil; didFail = false; return
            }
            didFail = false; isLoading = true
            defer { isLoading = false }
            let img = await ToolService.shared.loadToolImage(from: urlString)
            if let img { image = img } else { didFail = true; image = nil }
        }
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tool.status.color.gradient)
            Image(systemName: tool.iconSystemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Filter Sections (shared between tools and supplies filter sheets)

struct FilterGroupBySection: View {
    @ObservedObject var filterState: ToolFilterState
    var modes: [OrganizationMode] = OrganizationMode.allCases

    var body: some View {
        Section("Group By") {
            ForEach(modes, id: \.self) { mode in
                Button {
                    filterState.organizationMode = mode
                } label: {
                    HStack {
                        Label(mode.displayName, systemImage: mode.icon).font(.body)
                        Spacer()
                        if filterState.organizationMode == mode {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .foregroundStyle(.primary)
            }
        }
    }
}

struct FilterStatusSection: View {
    @ObservedObject var filterState: ToolFilterState
    var statuses: [ItemStatus] = ItemStatus.toolRelevant

    var body: some View {
        Section("Status") {
            ForEach(statuses, id: \.self) { status in
                Button {
                    if filterState.selectedStatuses.contains(status) {
                        filterState.selectedStatuses.remove(status)
                    } else {
                        filterState.selectedStatuses.insert(status)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle().fill(status.color).frame(width: 10, height: 10)
                        Text(status.displayName).font(.body)
                        Spacer()
                        if filterState.selectedStatuses.contains(status) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .foregroundStyle(.primary)
            }
        }
    }
}
