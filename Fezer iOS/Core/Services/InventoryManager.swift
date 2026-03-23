import Foundation

// MARK: - Inventory Manager

class InventoryManager: ObservableObject {
    static let shared = InventoryManager()
    private init() {}

    // MARK: - Generic Sort

    func inventorySort<Item: InventoryItem>(_ a: Item, _ b: Item) -> Bool {
        if a.status.sortRank != b.status.sortRank {
            return a.status.sortRank < b.status.sortRank
        }
        let nameCmp = a.name.localizedCaseInsensitiveCompare(b.name)
        if nameCmp != .orderedSame { return nameCmp == .orderedAscending }
        return a.id.uuidString < b.id.uuidString
    }

    // MARK: - Generic Organization

    func organizeByProject<Item: InventoryItem>(_ items: [Item]) -> [InventoryGroup<Item>] {
        Dictionary(grouping: items) { $0.projectName ?? "Unassigned" }
            .map { InventoryGroup(key: $0.key, displayName: $0.key, items: $0.value.sorted(by: inventorySort)) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    func organizeByCategory<Item: InventoryItem>(_ items: [Item]) -> [InventoryGroup<Item>] {
        Dictionary(grouping: items) { $0.category ?? "Uncategorized" }
            .map { InventoryGroup(key: $0.key, displayName: $0.key, items: $0.value.sorted(by: inventorySort)) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    func organizeByStatus<Item: InventoryItem>(_ items: [Item]) -> [InventoryGroup<Item>] {
        let grouped = Dictionary(grouping: items) { $0.status }
        return ItemStatus.allCases.compactMap { status in
            guard let group = grouped[status], !group.isEmpty else { return nil }
            return InventoryGroup(
                key: status.rawValue,
                displayName: status.displayName,
                icon: status.icon,
                tint: status.statusColorName,
                items: group.sorted(by: inventorySort)
            )
        }
    }

    // MARK: - Tool-specific Organization

    func organizeByOwnership(_ tools: [Tool]) -> [InventoryGroup<Tool>] {
        let personal = tools.filter { $0.companyId == nil }
        let byCompany = Dictionary(grouping: tools.filter { $0.companyId != nil }) { $0.companyId! }
        var groups: [InventoryGroup<Tool>] = []
        if !personal.isEmpty {
            groups.append(InventoryGroup(
                key: "personal",
                displayName: "My Tools",
                icon: "person.fill",
                companyId: nil,
                items: personal.sorted(by: inventorySort)
            ))
        }
        for (companyId, companyTools) in byCompany.sorted(by: {
            ($0.value.first?.companyName ?? "").localizedCaseInsensitiveCompare($1.value.first?.companyName ?? "") == .orderedAscending
        }) {
            let name = companyTools.first?.companyName ?? "Company"
            groups.append(InventoryGroup(
                key: companyId.uuidString,
                displayName: name,
                icon: "building.2",
                companyId: companyId,
                items: companyTools.sorted(by: inventorySort)
            ))
        }
        return groups
    }

    func organizeByBundle(_ tools: [Tool]) -> [InventoryGroup<Tool>] {
        Dictionary(grouping: tools) { tool in
            tool.bundleId?.uuidString ?? "loose-tools"
        }
            .map { key, groupedTools in
                let bundleId = groupedTools.first?.bundleId
                let displayName: String
                if bundleId == nil {
                    displayName = "Loose Tools"
                } else {
                    let rawName = groupedTools.first?.bundleName?.trimmingCharacters(in: .whitespacesAndNewlines)
                    displayName = (rawName?.isEmpty == false ? rawName! : "Unnamed Bundle")
                }

                return InventoryGroup(
                    key: key,
                    displayName: displayName,
                    bundleId: bundleId,
                    items: groupedTools.sorted(by: inventorySort)
                )
            }
            .sorted {
                if $0.displayName == "Loose Tools" { return false }
                if $1.displayName == "Loose Tools" { return true }
                let nameOrder = $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
                if nameOrder != .orderedSame { return nameOrder == .orderedAscending }
                return $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending
            }
    }

    // MARK: - Generic Filtering

    func filter<Item: InventoryItem>(_ items: [Item], searchText: String, selectedStatuses: Set<ItemStatus> = Set(ItemStatus.allCases)) -> [Item] {
        items.filter { item in
            let matchesSearch = searchText.isEmpty
                || item.name.localizedCaseInsensitiveContains(searchText)
                || (item.category?.localizedCaseInsensitiveContains(searchText) ?? false)
                || (item.serialNumber?.localizedCaseInsensitiveContains(searchText) ?? false)
                || (item.projectName?.localizedCaseInsensitiveContains(searchText) ?? false)
            let matchesStatus = selectedStatuses.isEmpty || selectedStatuses.contains(item.status)
            return matchesSearch && matchesStatus
        }
    }

    func filterTools(_ tools: [Tool], with state: ToolFilterState) -> [Tool] {
        tools.filter { tool in
            let matchesSearch = state.searchText.isEmpty
                || tool.name.localizedCaseInsensitiveContains(state.searchText)
                || (tool.category?.localizedCaseInsensitiveContains(state.searchText) ?? false)
                || tool.tagNames.contains(where: { $0.localizedCaseInsensitiveContains(state.searchText) })
                || (tool.serialNumber?.localizedCaseInsensitiveContains(state.searchText) ?? false)
                || (tool.projectName?.localizedCaseInsensitiveContains(state.searchText) ?? false)
                || (tool.bundleName?.localizedCaseInsensitiveContains(state.searchText) ?? false)
            let matchesStatus = state.selectedStatuses.isEmpty || state.selectedStatuses.contains(tool.status)
            return matchesSearch && matchesStatus
        }
    }

    // MARK: - Statistics

    func stats(from tools: [Tool]) -> InventoryStats {
        let statusCounts = Dictionary(grouping: tools, by: \.status).mapValues(\.count)
        let attention = tools.filter { $0.status == .maintenance || $0.status == .lost }.count
        return InventoryStats(
            total: tools.count,
            totalValue: tools.compactMap(\.purchasePrice).reduce(0, +),
            needingAttention: attention,
            available: statusCounts[.available] ?? 0,
            checkedOut: statusCounts[.checkedOut] ?? 0,
            maintenance: statusCounts[.maintenance] ?? 0,
            lost: statusCounts[.lost] ?? 0
        )
    }

    // MARK: - Batch Operations

    private func moveToProject<Item: InventoryItem>(
        _ ids: Set<UUID>,
        projectId: UUID?,
        items: inout [Item],
        update: (Item) async throws -> Void
    ) async throws {
        var targetProject: Project?
        if let pid = projectId {
            targetProject = await ProjectManager.shared.getProject(by: pid)
        }
        for id in ids {
            guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
            items[index].projectId = projectId
            items[index].projectName = targetProject?.name
            items[index].projectLocation = targetProject?.location
            try await update(items[index])
        }
    }

    func moveToProject(_ toolIds: Set<UUID>, projectId: UUID?, tools: inout [Tool]) async throws {
        try await moveToProject(toolIds, projectId: projectId, items: &tools) { try await ToolService.shared.update($0) }
    }

    func moveSuppliesToProject(_ supplyIds: Set<UUID>, projectId: UUID?, supplies: inout [Supply]) async throws {
        try await moveToProject(supplyIds, projectId: projectId, items: &supplies) { try await SupplyService.shared.update($0) }
    }

    func updateStatus(_ toolIds: Set<UUID>, to status: ItemStatus, tools: inout [Tool]) async throws {
        let service = ToolService.shared
        for id in toolIds {
            guard let index = tools.firstIndex(where: { $0.id == id }) else { continue }
            tools[index].status = status
            _ = try await service.update(tools[index])
        }
    }
}

// Backward compatibility
typealias ToolsManagerService = InventoryManager

// MARK: - Unified Inventory Group

struct InventoryGroup<Item: InventoryItem>: Identifiable {
    let id: String
    let displayName: String
    var icon: String?
    var tint: String?
    var companyId: UUID?
    var bundleId: UUID?
    let items: [Item]

    init(
        key: String,
        displayName: String,
        icon: String? = nil,
        tint: String? = nil,
        companyId: UUID? = nil,
        bundleId: UUID? = nil,
        items: [Item]
    ) {
        self.id = key
        self.displayName = displayName
        self.icon = icon
        self.tint = tint
        self.companyId = companyId
        self.bundleId = bundleId
        self.items = items
    }

    var totalValue: Double { items.compactMap(\.purchasePrice).reduce(0, +) }
    var formattedValue: String { Formatters.currency.string(from: NSNumber(value: totalValue)) ?? "$0.00" }
}

// MARK: - Stats

struct InventoryStats {
    let total: Int
    let totalValue: Double
    let needingAttention: Int
    let available: Int
    let checkedOut: Int
    let maintenance: Int
    let lost: Int

    var formattedTotalValue: String { Formatters.currency.string(from: NSNumber(value: totalValue)) ?? "$0.00" }
}

typealias ToolsStats = InventoryStats

struct DetailedInventoryStats {
    let basic: InventoryStats
    let categoryBreakdown: [CategoryStat]
    let projectBreakdown: [ProjectStat]
    let statusBreakdown: [StatusStat]
    let averageValue: Double
    let medianValue: Double
    let highestValueTool: Tool?
    let toolsWithPrice: Int
    let toolsWithoutPrice: Int
    let valueAtRisk: Double
    let newestTool: Tool?
    let oldestTool: Tool?

    struct CategoryStat: Identifiable {
        var id: String { name }
        let name: String
        let count: Int
        let value: Double
        var formattedValue: String { Formatters.currency.string(from: NSNumber(value: value)) ?? "$0.00" }
        var percentage: Double
    }

    struct ProjectStat: Identifiable {
        var id: String { name }
        let name: String
        let count: Int
        let value: Double
        let tools: [Tool]
        var formattedValue: String { Formatters.currency.string(from: NSNumber(value: value)) ?? "$0.00" }
        var percentage: Double
    }

    struct StatusStat: Identifiable {
        var id: ItemStatus { status }
        let status: ItemStatus
        let count: Int
        let value: Double
        let tools: [Tool]
        var formattedValue: String { Formatters.currency.string(from: NSNumber(value: value)) ?? "$0.00" }
        var percentage: Double
    }

    var formattedAverageValue: String { Formatters.currency.string(from: NSNumber(value: averageValue)) ?? "$0.00" }
    var formattedMedianValue: String { Formatters.currency.string(from: NSNumber(value: medianValue)) ?? "$0.00" }
    var formattedValueAtRisk: String { Formatters.currency.string(from: NSNumber(value: valueAtRisk)) ?? "$0.00" }

    var healthScore: Double {
        guard basic.total > 0 else { return 1.0 }
        return Double(basic.available + basic.checkedOut) / Double(basic.total)
    }

    static func compute(from tools: [Tool]) -> DetailedInventoryStats {
        let manager = InventoryManager.shared
        let basic = manager.stats(from: tools)

        let prices = tools.compactMap(\.purchasePrice).filter { $0 > 0 }
        let sortedPrices = prices.sorted()
        let median: Double = {
            guard !sortedPrices.isEmpty else { return 0 }
            let mid = sortedPrices.count / 2
            if sortedPrices.count.isMultiple(of: 2) {
                return (sortedPrices[mid - 1] + sortedPrices[mid]) / 2
            }
            return sortedPrices[mid]
        }()
        let avg = prices.isEmpty ? 0 : prices.reduce(0, +) / Double(prices.count)
        let highestTool = tools.max(by: { ($0.purchasePrice ?? 0) < ($1.purchasePrice ?? 0) })

        let riskTools = tools.filter { $0.status == .maintenance || $0.status == .lost }
        let riskValue = riskTools.compactMap(\.purchasePrice).reduce(0, +)

        let catGroups = manager.organizeByCategory(tools)
        let categoryStats = catGroups.map { group in
            CategoryStat(
                name: group.displayName,
                count: group.items.count,
                value: group.totalValue,
                percentage: tools.isEmpty ? 0 : Double(group.items.count) / Double(tools.count)
            )
        }.sorted { $0.count > $1.count }

        let projGroups = manager.organizeByProject(tools)
        let projectStats = projGroups.map { group in
            ProjectStat(
                name: group.displayName,
                count: group.items.count,
                value: group.totalValue,
                tools: group.items,
                percentage: tools.isEmpty ? 0 : Double(group.items.count) / Double(tools.count)
            )
        }.sorted { $0.count > $1.count }

        let statusStats = ItemStatus.toolRelevant.map { status in
            let matching = tools.filter { $0.status == status }
            return StatusStat(
                status: status,
                count: matching.count,
                value: matching.compactMap(\.purchasePrice).reduce(0, +),
                tools: matching,
                percentage: tools.isEmpty ? 0 : Double(matching.count) / Double(tools.count)
            )
        }

        let sortedByDate = tools.sorted { $0.createdAt < $1.createdAt }

        return DetailedInventoryStats(
            basic: basic,
            categoryBreakdown: categoryStats,
            projectBreakdown: projectStats,
            statusBreakdown: statusStats,
            averageValue: avg,
            medianValue: median,
            highestValueTool: highestTool,
            toolsWithPrice: prices.count,
            toolsWithoutPrice: tools.count - prices.count,
            valueAtRisk: riskValue,
            newestTool: sortedByDate.last,
            oldestTool: sortedByDate.first
        )
    }
}

// MARK: - Organization Mode

enum OrganizationMode: String, CaseIterable {
    case ownership, project, category, status, bundle

    var displayName: String {
        switch self {
        case .ownership: return "By Owner"
        case .project: return "By Project"
        case .category: return "By Category"
        case .status: return "By Status"
        case .bundle: return "By Bundle"
        }
    }

    var icon: String {
        switch self {
        case .ownership: return "person.2"
        case .project: return "building.2"
        case .category: return "folder"
        case .status: return "checkmark.circle"
        case .bundle: return "tray.2.fill"
        }
    }

    static var supplyCases: [OrganizationMode] { [.project, .category, .status] }
}

typealias ToolsOrganization = OrganizationMode

// MARK: - Filter State

class ToolFilterState: ObservableObject {
    /// All statuses shown in the filter UI for this screen; when `selectedStatuses` matches, status filter is widened to “any.”
    let applicableStatuses: Set<ItemStatus>
    @Published var searchText = ""
    @Published var organizationMode: OrganizationMode = .ownership
    @Published var selectedStatuses: Set<ItemStatus>
    @Published var showArchived = false
    @Published var isInBatchMode = false
    @Published var selectedToolIds: Set<UUID> = []

    init(applicableStatuses: Set<ItemStatus> = Set(ItemStatus.allCases)) {
        self.applicableStatuses = applicableStatuses
        self.selectedStatuses = applicableStatuses
    }

    var hasActiveFilters: Bool {
        !searchText.isEmpty || selectedStatuses != applicableStatuses || showArchived
    }

    func clearFilters() {
        searchText = ""
        selectedStatuses = applicableStatuses
        showArchived = false
    }

    func toggleToolSelection(_ toolId: UUID) {
        if selectedToolIds.contains(toolId) { selectedToolIds.remove(toolId) }
        else { selectedToolIds.insert(toolId) }
    }

    func clearSelection() { selectedToolIds.removeAll() }

    func selectAll(tools: [Tool]) {
        selectedToolIds = Set(tools.map(\.id))
    }
}
