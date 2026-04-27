import SwiftUI

struct MySuppliesView: View {
    @Binding var searchText: String
    @Binding var addSupplyTrigger: Bool
    @Binding var bulkAddTrigger: Bool
    @Binding var supplySelection: (selectedIds: Set<UUID>, supplies: [Supply])?

    @ObservedObject var inventory: InventoryScreenViewModel

    @StateObject private var filterState = ToolFilterState(applicableStatuses: Set(ItemStatus.supplyRelevant))
    @State private var errorMessage: String?
    @State private var scrollPositionSupplyId: UUID?
    @State private var collapsedSectionKeys: Set<String> = []
    @State private var collapsedCategoryKeys: Set<String> = []
    @State private var showFilter = false
    @State private var isCreating = false
    @State private var pendingSupplyIds: Set<UUID> = []
    @State private var supplyToPrint: Supply?
    @State private var showSingleSupplyPrint = false
    @State private var showSectionDeleteConfirm = false
    @State private var sectionToDelete: (title: String, ids: Set<UUID>)?
    @State private var debouncedSuppliesReloadTask: Task<Void, Never>?
    @State private var lastTappedIdForRange: UUID?

    private let childRowInsets = EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 16)

    private var isSelecting: Bool { supplySelection != nil }
    private var selectedIds: Set<UUID> { supplySelection?.selectedIds ?? [] }

    // MARK: - Selection Helpers

    private func setSelection(_ ids: Set<UUID>) {
        supplySelection = ids.isEmpty ? nil : (selectedIds: ids, supplies: inventory.supplies)
    }

    private func exitSelectionMode() {
        supplySelection = nil
        lastTappedIdForRange = nil
    }

    private func enterSelectionMode(selecting id: UUID? = nil) {
        supplySelection = (id.map { [$0] } ?? [], inventory.supplies)
        lastTappedIdForRange = id
    }

    private func performRangeSelect(to targetId: UUID) {
        let ordered = displayOrderedSupplies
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
            if inventory.isLoadingSupplies && inventory.supplies.isEmpty {
                InventoryLinearLoadingState(tint: .orange)
            } else {
                suppliesList
            }
        }
        .onChange(of: searchText) { _, newValue in filterState.searchText = newValue }
        .onChange(of: addSupplyTrigger) { _, triggered in
            guard triggered else { return }
            Task { await quickCreateSupply() }
            addSupplyTrigger = false
        }
        .task {
            if addSupplyTrigger { addSupplyTrigger = false; await quickCreateSupply() }
            filterState.organizationMode = .project
            await inventory.loadSupplies(force: false)
        }
        .toolbar { toolbarContent }
        .refreshable { await inventory.loadSupplies(force: true) }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.suppliesInventoryChanged)) { _ in
            debouncedSuppliesReloadTask?.cancel()
            debouncedSuppliesReloadTask = Task {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                await inventory.loadSupplies(force: true)
            }
        }
        .sheet(isPresented: $showFilter) { filterSheet }
        .sheet(isPresented: $showSingleSupplyPrint, onDismiss: { supplyToPrint = nil }) {
            if let s = supplyToPrint {
                NavigationStack { SupplyQRCodesPrintPreviewView(supplies: [s]) }
            }
        }
        .onChange(of: inventory.supplies) { _, _ in
            guard supplySelection != nil else { return }
            supplySelection = (selectedIds: selectedIds, supplies: inventory.supplies)
        }
        .confirmationDialog(
            "Delete all supplies in \(sectionToDelete?.title ?? "this section")?",
            isPresented: $showSectionDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete \(sectionToDelete?.ids.count ?? 0) Supplies", role: .destructive) {
                if let info = sectionToDelete {
                    Task { await deleteSectionSupplies(info.ids) }
                }
                sectionToDelete = nil
            }
        } message: {
            Text("All supplies in this section will be permanently deleted.")
        }
        .alert("Error", isPresented: Binding(
            get: { (errorMessage ?? inventory.suppliesError) != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? inventory.suppliesError ?? "Unknown error")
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
                    Divider()
                    Button { showFilter = true } label: {
                        Label("Filter & Group", systemImage: "line.3.horizontal.decrease.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
    }

    // MARK: - List

    private var suppliesList: some View {
        List {
            if inventory.supplies.isEmpty {
                Section {
                    OrgEmptyState(
                        icon: "shippingbox.fill",
                        title: "No Supplies Yet",
                        message: "Tap + to add consumables and track stock levels",
                        action: { Task { await quickCreateSupply() } },
                        actionLabel: "Add Supply"
                    )
                    .listRowInsets(EdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 16))
                    .listRowBackground(Color(.systemGroupedBackground))
                }
            } else {
                if isSelecting {
                    InventorySelectionHeader(
                        selectedCount: selectedIds.count,
                        totalCount: filteredSupplies.count,
                        onToggleAll: {
                            let all = Set(filteredSupplies.map(\.id))
                            setSelection(selectedIds.count == all.count ? [] : all)
                        }
                    )
                }
                organizedSections
                if inventory.hasMoreSupplies {
                    InventoryLoadMoreSection(
                        label: "Load more supplies",
                        isLoading: inventory.isLoadingMoreSupplies,
                        onLoadMore: { Task { await inventory.loadMoreSupplies() } }
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, 80)
        .scrollDismissesKeyboard(.immediately)
        .scrollPosition(id: $scrollPositionSupplyId, anchor: .top)
    }

    // MARK: - Organized Sections

    @ViewBuilder
    private var organizedSections: some View {
        let manager = InventoryManager.shared
        let filtered = filteredSupplies

        switch filterState.organizationMode {
        case .project, .ownership:
            let groups = manager.organizeByProject(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "building.2" }, sectionTint: { _ in .accentColor }, showCategorySubgroups: true)
        case .category:
            let groups = manager.organizeByCategory(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "folder" }, sectionTint: { _ in .indigo }, showCategorySubgroups: false)
        case .status:
            let groups = manager.organizeByStatus(filtered)
            groupedSections(groups: groups, sectionIcon: { g in g.icon ?? "checkmark.circle" }, sectionTint: { g in ItemStatus(rawValue: g.id)?.color ?? .gray }, showCategorySubgroups: true)
        case .bundle:
            let groups = manager.organizeByProject(filtered)
            groupedSections(groups: groups, sectionIcon: { _ in "building.2" }, sectionTint: { _ in .accentColor }, showCategorySubgroups: true)
        }
    }

    @ViewBuilder
    private func groupedSections(
        groups: [InventoryGroup],
        sectionIcon: @escaping (InventoryGroup) -> String,
        sectionTint: @escaping (InventoryGroup) -> Color,
        showCategorySubgroups: Bool
    ) -> some View {
        let keys = groups.map { sectionKey($0.displayName) }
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
                            ForEach(group.items) { supply in
                                supplyRow(supply).listRowInsets(childRowInsets)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func categorySubgroupedItems(_ supplies: [Supply], parentKey: String) -> some View {
        let categoryGroups = Dictionary(grouping: supplies) { supply in
            supply.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? supply.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "Uncategorized"
        }
        let categoryNames = categoryGroups.keys.sorted { a, b in
            if a == "Uncategorized" { return false }
            if b == "Uncategorized" { return true }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }

        ForEach(categoryNames, id: \.self) { categoryName in
            let catSupplies = categoryGroups[categoryName] ?? []
            let catKey = "cat::\(parentKey)::\(categoryName)"

            CollapsibleCategorySubheader(
                title: categoryName,
                count: catSupplies.count,
                isCollapsed: collapsedCategoryKeys.contains(catKey),
                onToggle: { toggleCategory(catKey) },
                categoryIds: isSelecting ? Set(catSupplies.map(\.id)) : nil,
                onSelectCategory: isSelecting ? { setSelection(selectedIds.union(Set(catSupplies.map(\.id)))) } : nil,
                onDeselectCategory: isSelecting ? { setSelection(selectedIds.subtracting(Set(catSupplies.map(\.id)))) } : nil
            )
            .listRowInsets(childRowInsets)

            if !collapsedCategoryKeys.contains(catKey) {
                ForEach(catSupplies.sorted(by: InventoryManager.shared.inventorySort)) { supply in
                    supplyRow(supply).listRowInsets(childRowInsets)
                }
            }
        }
    }

    // MARK: - Section Helpers

    private func sectionKey(_ value: String) -> String {
        "\(filterState.organizationMode.rawValue)::\(value)"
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
    private func supplyRow(_ supply: Supply) -> some View {
        if isSelecting {
            InventorySelectionRow(
                isSelected: selectedIds.contains(supply.id),
                accentColor: .orange,
                onToggle: {
                    var next = selectedIds
                    if next.contains(supply.id) { next.remove(supply.id) } else { next.insert(supply.id) }
                    setSelection(next)
                    lastTappedIdForRange = supply.id
                },
                onLongPress: { performRangeSelect(to: supply.id) },
                content: { supplyRowContent(supply, isPending: pendingSupplyIds.contains(supply.id)) }
            )
        } else {
            NavigationLink {
                SupplyDetailView(
                    supplyId: supply.id,
                    initialSupply: supply,
                    autoLoad: false,
                    onDelete: { removedId in
                        var next = inventory.supplies
                        next.removeAll { $0.id == removedId }
                        if next.isEmpty {
                            scrollPositionSupplyId = nil
                            var t = Transaction()
                            t.animation = nil
                            withTransaction(t) { inventory.setSupplies(next) }
                        } else {
                            inventory.setSupplies(next)
                        }
                    },
                    onUpdate: { Task { await inventory.loadSupplies(force: true) } }
                )
            } label: {
                supplyRowContent(supply, isPending: pendingSupplyIds.contains(supply.id))
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) { Task { await deleteSupply(supply) } } label: {
                    Label("Delete", systemImage: "trash")
                }
                .tint(.red)
            }
            .contextMenu {
                Button { withAnimation { enterSelectionMode(selecting: supply.id) } } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
                Button { supplyToPrint = supply; showSingleSupplyPrint = true } label: {
                    Label("Print", systemImage: "printer")
                }
                Divider()
                Button(role: .destructive) { Task { await deleteSupply(supply) } } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func supplyRowContent(_ supply: Supply, isPending: Bool = false) -> some View {
        HStack(spacing: 14) {
            SupplyAvatarView(supply: supply, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(supply.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    if let comp = supply.compartmentProgress {
                        Text(comp.ultraCompactDisplay)
                            .fontWeight(.medium)
                            .foregroundStyle(supply.quantity > 0 ? .blue : .orange)
                    } else {
                        Text(supply.quantityDisplay)
                            .fontWeight(.medium)
                            .foregroundStyle(supply.quantity > 0 ? .blue : .orange)
                    }
                    if let cat = supply.category {
                        Text("·").foregroundStyle(.quaternary)
                        Text(cat).foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)

                if supply.showsProgressBar, let frac = supply.progressFraction {
                    ProgressView(value: frac)
                        .tint(frac > 0.2 ? .blue : .orange)
                        .scaleEffect(x: 1, y: 1.2, anchor: .center)
                }
            }

            Spacer(minLength: 8)

            if isPending {
                ProgressView()
                    .controlSize(.small)
            } else if let price = supply.purchasePrice, price > 0 {
                Text(supply.formattedPrice)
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
                FilterGroupBySection(filterState: filterState, modes: OrganizationMode.supplyCases)
                FilterStatusSection(filterState: filterState, statuses: ItemStatus.supplyRelevant)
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

    private var filteredSupplies: [Supply] {
        InventoryManager.shared.filter(inventory.supplies, searchText: filterState.searchText, selectedStatuses: filterState.selectedStatuses)
    }

    private var displayOrderedSupplies: [Supply] {
        let manager = InventoryManager.shared
        let filtered = filteredSupplies
        switch filterState.organizationMode {
        case .project, .ownership, .bundle:
            let groups = manager.organizeByProject(filtered)
            return flattenSuppliesWithSubcategories(groups)
        case .category:
            let groups = manager.organizeByCategory(filtered)
            return groups.flatMap { $0.items }
        case .status:
            let groups = manager.organizeByStatus(filtered)
            return flattenSuppliesWithSubcategories(groups)
        }
    }

    private func flattenSuppliesWithSubcategories(_ groups: [InventoryGroup]) -> [Supply] {
        groups.flatMap { group in
            let categoryGroups = Dictionary(grouping: group.items) { supply in
                supply.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? supply.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                    : "Uncategorized"
            }
            let categoryNames = categoryGroups.keys.sorted { a, b in
                if a == "Uncategorized" { return false }
                if b == "Uncategorized" { return true }
                return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
            }
            return categoryNames.flatMap { (categoryGroups[$0] ?? []).sorted(by: InventoryManager.shared.inventorySort) }
        }
    }

    // MARK: - Data Operations

    private func quickCreateSupply() async {
        guard !isCreating else { return }
        isCreating = true
        defer { isCreating = false }

        let orgId: UUID
        do {
            orgId = try await ProfileContextStore.shared.resolvedWorkspaceOrgId()
        } catch {
            await MainActor.run { errorMessage = "Could not resolve workspace: \(error.localizedDescription)" }
            return
        }

        let placeholderId = UUID()
        let optimistic = Obj.supply(id: placeholderId, name: "New Supply", orgId: orgId)

        await MainActor.run {
            withAnimation(.snappy(duration: 0.35)) {
                var next = inventory.supplies
                next.insert(optimistic, at: 0)
                inventory.setSupplies(next)
                pendingSupplyIds.insert(placeholderId)
                scrollPositionSupplyId = placeholderId
            }
        }

        do {
            let created = try await SupplyService.shared.add(optimistic)
            await MainActor.run {
                withAnimation(.snappy(duration: 0.25)) {
                    var next = inventory.supplies
                    next.removeAll { $0.id == placeholderId }
                    next.insert(created, at: 0)
                    inventory.setSupplies(next)
                    pendingSupplyIds.remove(placeholderId)
                    scrollPositionSupplyId = created.id
                }
            }
        } catch {
            await MainActor.run {
                withAnimation(.snappy(duration: 0.25)) {
                    var next = inventory.supplies
                    next.removeAll { $0.id == placeholderId }
                    inventory.setSupplies(next)
                    pendingSupplyIds.remove(placeholderId)
                    errorMessage = "Failed to create supply: \(error.localizedDescription)"
                }
            }
        }
    }

    private func deleteSupply(_ supply: Supply) async {
        do {
            try await SupplyService.shared.delete(supply)
            await MainActor.run {
                var next = inventory.supplies
                next.removeAll { $0.id == supply.id }
                let willBeEmpty = next.isEmpty
                if willBeEmpty {
                    scrollPositionSupplyId = nil
                    var t = Transaction()
                    t.animation = nil
                    withTransaction(t) { inventory.setSupplies(next) }
                } else {
                    inventory.setSupplies(next)
                }
            }
        } catch {
            await MainActor.run { errorMessage = "Failed to delete: \(error.localizedDescription)" }
        }
    }

    private func deleteSectionSupplies(_ supplyIds: Set<UUID>) async {
        for id in supplyIds {
            guard let supply = inventory.supplies.first(where: { $0.id == id }) else { continue }
            do {
                try await SupplyService.shared.delete(supply)
                await MainActor.run {
                    var next = inventory.supplies
                    next.removeAll { $0.id == id }
                    let willBeEmpty = next.isEmpty
                    if willBeEmpty {
                        scrollPositionSupplyId = nil
                        var t = Transaction()
                        t.animation = nil
                        withTransaction(t) { inventory.setSupplies(next) }
                    } else {
                        inventory.setSupplies(next)
                    }
                }
            } catch {
                errorMessage = "Failed to delete \(supply.name): \(error.localizedDescription)"
                break
            }
        }
    }
}
