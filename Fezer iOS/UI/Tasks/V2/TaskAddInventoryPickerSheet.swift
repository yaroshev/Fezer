import SwiftUI

struct TaskAddInventoryPickerSheet: View {
    let task: TaskDetailed
    let excludedObjectIds: Set<UUID>
    var onPick: (Obj) -> Void
    var onPickMany: ([Obj]) -> Void
    var onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss

    private enum PickKind: String, CaseIterable {
        case tools = "Tools"
        case supplies = "Supplies"
    }

    @StateObject private var filterState: ToolFilterState

    @State private var kind: PickKind = .tools
    @State private var baseTools: [Obj] = []
    @State private var baseSupplies: [Obj] = []
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var scopedProjectId: UUID?
    @State private var scopedProjectTitle: String?

    @State private var collapsedSectionKeys: Set<String> = []
    @State private var collapsedCategoryKeys: Set<String> = []
    @State private var isSelecting = false
    @State private var selectedIds: Set<UUID> = []
    @State private var lastTappedId: UUID?
    @State private var showFilterSheet = false

    private let childRowInsets = EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 16)

    init(
        task: TaskDetailed,
        excludedObjectIds: Set<UUID>,
        onPick: @escaping (Obj) -> Void,
        onPickMany: @escaping ([Obj]) -> Void = { _ in },
        onCancel: @escaping () -> Void
    ) {
        self.task = task
        self.excludedObjectIds = excludedObjectIds
        self.onPick = onPick
        self.onPickMany = onPickMany
        self.onCancel = onCancel
        let applicable = Set(ItemStatus.toolRelevant).union(Set(ItemStatus.supplyRelevant))
        let fs = ToolFilterState(applicableStatuses: applicable)
        fs.organizationMode = .project
        _filterState = StateObject(wrappedValue: fs)
    }

    private var statusOptionsForPicker: [ItemStatus] {
        let s = filterState.applicableStatuses
        return ItemStatus.allCases.filter { s.contains($0) }
    }

    /// Raw list for current segment, minus already linked.
    private var rawList: [Obj] {
        let base = kind == .tools ? baseTools : baseSupplies
        return base.filter { !excludedObjectIds.contains($0.id) }
    }

    /// Search + status filters (same idea as My Tools).
    private var filteredList: [Obj] {
        InventoryManager.shared.filter(
            rawList,
            searchText: filterState.searchText,
            selectedStatuses: filterState.selectedStatuses
        )
    }

    private var organizedGroups: [InventoryGroup] {
        let manager = InventoryManager.shared
        let items = filteredList
        switch filterState.organizationMode {
        case .ownership: return manager.organizeByOwnership(items)
        case .project: return manager.organizeByProject(items)
        case .category: return manager.organizeByCategory(items)
        case .status: return manager.organizeByStatus(items)
        case .bundle: return manager.organizeByBundle(items)
        }
    }

    private var displayOrdered: [Obj] {
        let manager = InventoryManager.shared
        let filtered = filteredList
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

    private func sectionKey(for group: InventoryGroup) -> String {
        "\(filterState.organizationMode.rawValue)::\(group.id)"
    }

    private func flattenGroups(_ groups: [InventoryGroup]) -> [Obj] {
        let keys = groups.map(sectionKey(for:))
        return keys.indices.flatMap { i in
            collapsedSectionKeys.contains(keys[i]) ? [] : groups[i].items
        }
    }

    private func flattenGroupsWithSubcategories(_ groups: [InventoryGroup]) -> [Obj] {
        let keys = groups.map(sectionKey(for:))
        return keys.indices.flatMap { i -> [Obj] in
            guard !collapsedSectionKeys.contains(keys[i]) else { return [] }
            let items = groups[i].items
            let categoryGroups = Dictionary(grouping: items) { o in
                o.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? o.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                    : "Uncategorized"
            }
            let categoryNames = categoryGroups.keys.sorted { a, b in
                if a == "Uncategorized" { return false }
                if b == "Uncategorized" { return true }
                return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
            }
            return categoryNames.flatMap { cat -> [Obj] in
                let catKey = "cat::\(keys[i])::\(cat)"
                guard !collapsedCategoryKeys.contains(catKey) else { return [] }
                return (categoryGroups[cat] ?? []).sorted(by: InventoryManager.shared.inventorySort)
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading inventory…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let loadError {
                    ContentUnavailableView(
                        "Couldn’t load",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else {
                    List {
                        scopeBannerSection

                        Section {
                            Picker("Type", selection: $kind) {
                                ForEach(PickKind.allCases, id: \.self) { k in
                                    Text(k.rawValue).tag(k)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        if isSelecting {
                            InventorySelectionHeader(
                                selectedCount: selectedIds.count,
                                totalCount: filteredList.count,
                                onToggleAll: {
                                    if selectedIds.count == filteredList.count {
                                        selectedIds.removeAll()
                                    } else {
                                        selectedIds = Set(filteredList.map(\.id))
                                    }
                                }
                            )
                            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color(.systemGroupedBackground))
                        }

                        if rawList.isEmpty {
                            Section {
                                emptyState
                            }
                            .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
                            .listRowBackground(Color.clear)
                        } else if filteredList.isEmpty {
                            Section {
                                Text("No matches")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 12)
                            }
                        } else {
                            groupedBody
                        }
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $filterState.searchText, prompt: "Search")
                }
            }
            .navigationTitle(isSelecting ? "Select items" : "Link items")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showFilterSheet = true
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityLabel("Filter and group")

                    if isSelecting {
                        Button("Done") {
                            withAnimation {
                                isSelecting = false
                                selectedIds.removeAll()
                                lastTappedId = nil
                            }
                        }
                        Button {
                            let picked = displayOrdered.filter { selectedIds.contains($0.id) }
                            guard !picked.isEmpty else { return }
                            onPickMany(picked)
                            dismiss()
                        } label: {
                            Text(selectedIds.isEmpty ? "Add" : "Add (\(selectedIds.count))")
                        }
                        .disabled(selectedIds.isEmpty)
                    } else {
                        Button("Select") {
                            withAnimation {
                                isSelecting = true
                                selectedIds.removeAll()
                                lastTappedId = nil
                            }
                        }
                        .disabled(rawList.isEmpty)
                    }
                }
            }
        }
        .task { await load() }
        .onChange(of: kind) { _, _ in
            selectedIds.removeAll()
            lastTappedId = nil
        }
        .sheet(isPresented: $showFilterSheet) {
            NavigationStack {
                List {
                    FilterGroupBySection(filterState: filterState, modes: OrganizationMode.allCases)
                    FilterStatusSection(filterState: filterState, statuses: statusOptionsForPicker)
                }
                .navigationTitle("Filter & Group")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showFilterSheet = false }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Reset") { filterState.clearFilters() }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    @ViewBuilder
    private var scopeBannerSection: some View {
        if scopedProjectTitle != nil || task.locationId != nil {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    if let title = scopedProjectTitle {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "building.2.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Project inventory")
                                    .font(.subheadline.weight(.semibold))
                                Text("Only items tagged to \(title).")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    if let lid = task.locationId {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Site")
                                    .font(.subheadline.weight(.semibold))
                                Text(siteBannerSubtitle(locationId: lid))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private func siteBannerSubtitle(locationId: UUID) -> String {
        let name = task.locationName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = (name?.isEmpty == false) ? name! : "This location"
        return "Only items whose home site or last scan matches \(label) are listed."
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(
                scopedProjectId != nil || task.locationId != nil ? "Nothing matches" : "Nothing to add",
                systemImage: scopedProjectId != nil ? "building.2" : "cube.transparent"
            )
        } description: {
            Text(emptyStateDetail)
                .multilineTextAlignment(.center)
        }
    }

    private var emptyStateDetail: String {
        if task.locationId != nil {
            return "Try another site assignment on the task, tag inventory to this project/site, or record a scan at this location."
        }
        if scopedProjectId != nil {
            return "Tag items to this project in Inventory, or adjust filters."
        }
        return "No tools or supplies in your organization match this search."
    }

    @ViewBuilder
    private var groupedBody: some View {
        let groups = organizedGroups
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
                        systemImage: sectionIcon(for: group),
                        tint: sectionTint(for: group),
                        isCollapsed: collapsedSectionKeys.contains(key),
                        onToggle: { toggleSection(key) },
                        sectionIds: isSelecting ? ids : nil,
                        onSelectSection: isSelecting ? { selectedIds.formUnion(ids) } : nil,
                        onDeselectSection: isSelecting ? { selectedIds = selectedIds.subtracting(ids) } : nil
                    )

                    if !collapsedSectionKeys.contains(key) {
                        if showCategorySubgroups {
                            categorySubgroupedItems(group.items, parentKey: key)
                        } else {
                            ForEach(group.items) { obj in
                                row(for: obj).listRowInsets(childRowInsets)
                            }
                        }
                    }
                }
            }
        }
    }

    private var showCategorySubgroups: Bool {
        switch filterState.organizationMode {
        case .ownership, .project, .status: return true
        case .category, .bundle: return false
        }
    }

    private func sectionIcon(for group: InventoryGroup) -> String {
        switch filterState.organizationMode {
        case .ownership:
            return group.companyId == nil ? "person.fill" : "building.2"
        case .project: return "building.2"
        case .category: return "folder"
        case .status:
            return ItemStatus(rawValue: group.id)?.icon ?? "checkmark.circle"
        case .bundle: return "tray.2.fill"
        }
    }

    private func sectionTint(for group: InventoryGroup) -> Color {
        switch filterState.organizationMode {
        case .ownership:
            return group.companyId == nil ? .green : .blue
        case .project: return .accentColor
        case .category: return .indigo
        case .status:
            return ItemStatus(rawValue: group.id)?.color ?? .gray
        case .bundle: return .teal
        }
    }

    @ViewBuilder
    private func categorySubgroupedItems(_ items: [Obj], parentKey: String) -> some View {
        let categoryGroups = Dictionary(grouping: items) { o in
            o.category?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? o.category!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "Uncategorized"
        }
        let categoryNames = categoryGroups.keys.sorted { a, b in
            if a == "Uncategorized" { return false }
            if b == "Uncategorized" { return true }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }

        ForEach(categoryNames, id: \.self) { categoryName in
            let catItems = categoryGroups[categoryName] ?? []
            let catKey = "cat::\(parentKey)::\(categoryName)"

            CollapsibleCategorySubheader(
                title: categoryName,
                count: catItems.count,
                isCollapsed: collapsedCategoryKeys.contains(catKey),
                onToggle: { toggleCategory(catKey) },
                categoryIds: isSelecting ? Set(catItems.map(\.id)) : nil,
                onSelectCategory: isSelecting ? { selectedIds.formUnion(Set(catItems.map(\.id))) } : nil,
                onDeselectCategory: isSelecting ? {
                    selectedIds = selectedIds.subtracting(Set(catItems.map(\.id)))
                } : nil
            )
            .listRowInsets(childRowInsets)

            if !collapsedCategoryKeys.contains(catKey) {
                ForEach(catItems.sorted(by: InventoryManager.shared.inventorySort)) { obj in
                    row(for: obj).listRowInsets(childRowInsets)
                }
            }
        }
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

    @ViewBuilder
    private func row(for obj: Obj) -> some View {
        if isSelecting {
            InventorySelectionRow(
                isSelected: selectedIds.contains(obj.id),
                accentColor: .accentColor,
                onToggle: {
                    if selectedIds.contains(obj.id) { selectedIds.remove(obj.id) }
                    else { selectedIds.insert(obj.id) }
                    lastTappedId = obj.id
                },
                onLongPress: { performRangeSelect(to: obj.id) },
                content: { rowContent(obj) }
            )
        } else {
            Button {
                onPick(obj)
                dismiss()
            } label: {
                rowContent(obj)
            }
            .buttonStyle(.plain)
        }
    }

    private func rowContent(_ obj: Obj) -> some View {
        HStack(spacing: 12) {
            InventoryObjectAvatarView(object: obj, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(obj.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(obj.isTool ? "Tool" : "Supply")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let p = obj.projectName?.trimmingCharacters(in: .whitespacesAndNewlines), !p.isEmpty {
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(p)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer()
            if !isSelecting {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func performRangeSelect(to targetId: UUID) {
        let ordered = displayOrdered
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetId }) else { return }
        let lastIndex = lastTappedId.flatMap { lid in ordered.firstIndex(where: { $0.id == lid }) } ?? 0
        let start = min(lastIndex, targetIndex)
        let end = max(lastIndex, targetIndex)
        let rangeIds = Set(ordered[start...end].map(\.id))
        selectedIds.formUnion(rangeIds)
        lastTappedId = targetId
    }

    private func load() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }

        do {
            if let pid = await TaskInventoryScope.resolvedProjectId(for: task) {
                scopedProjectId = pid
                scopedProjectTitle = await TaskInventoryScope.resolvedProjectTitle(for: task, projectId: pid)
                async let t = Store.shared.objectsForProject(pid, type: .tool, limit: 500)
                async let s = Store.shared.objectsForProject(pid, type: .supply, limit: 500)
                let (rawT, rawS) = try await (t, s)
                baseTools = try await TaskInventoryScope.filterEligibleInventory(rawT, task: task)
                baseSupplies = try await TaskInventoryScope.filterEligibleInventory(rawS, task: task)
            } else {
                scopedProjectId = nil
                scopedProjectTitle = nil
                async let t = Store.shared.tools(limit: 500, offset: 0, archived: false)
                async let s = Store.shared.supplies(limit: 500, offset: 0)
                let (rawT, rawS) = try await (t, s)
                baseTools = try await TaskInventoryScope.filterEligibleInventory(rawT, task: task)
                baseSupplies = try await TaskInventoryScope.filterEligibleInventory(rawS, task: task)
            }
        } catch {
            loadError = error.localizedDescription
            baseTools = []
            baseSupplies = []
        }
    }
}
