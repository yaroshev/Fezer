import Foundation

@MainActor
final class InventoryScreenViewModel: ObservableObject {
    @Published private(set) var tools: [Tool] = []
    @Published private(set) var archivedTools: [Tool] = []
    @Published private(set) var supplies: [Supply] = []
    @Published private(set) var bundles: [ToolBundle] = []

    @Published private(set) var isLoadingTools = false
    @Published private(set) var isLoadingArchivedTools = false
    @Published private(set) var isLoadingSupplies = false
    @Published private(set) var isLoadingMoreTools = false
    @Published private(set) var isLoadingMoreSupplies = false

    @Published private(set) var hasMoreTools = true
    @Published private(set) var hasMoreSupplies = true

    @Published var toolsError: String?
    @Published var suppliesError: String?

    private var toolsOffset = 0
    private var suppliesOffset = 0
    private var didLoadTools = false
    private var didLoadSupplies = false
    private var didLoadBundles = false

    func loadTools(force: Bool = false) async {
        guard !isLoadingTools else { return }
        guard force || !didLoadTools else { return }
        isLoadingTools = true
        toolsError = nil
        if force {
            toolsOffset = 0
            hasMoreTools = true
        }
        defer { isLoadingTools = false }
        do {
            async let toolsTask = ToolService.shared.fetchPage(limit: ToolService.pageSize, offset: toolsOffset)
            async let bundlesTask = ToolBundleService.shared.fetchAll()
            let (fetchedTools, fetchedBundles) = try await (toolsTask, bundlesTask)
            tools = fetchedTools
            bundles = fetchedBundles
            didLoadTools = true
            didLoadBundles = true
            toolsOffset = fetchedTools.count
            hasMoreTools = fetchedTools.count >= ToolService.pageSize
        } catch is CancellationError {
            // Ignore cancellation.
        } catch {
            toolsError = "Failed to load tools: \(error.localizedDescription)"
        }
    }

    func loadMoreTools() async {
        guard hasMoreTools, !isLoadingMoreTools, !isLoadingTools else { return }
        isLoadingMoreTools = true
        defer { isLoadingMoreTools = false }
        do {
            let fetched = try await ToolService.shared.fetchPage(limit: ToolService.pageSize, offset: toolsOffset)
            tools.append(contentsOf: fetched)
            toolsOffset += fetched.count
            hasMoreTools = fetched.count >= ToolService.pageSize
        } catch is CancellationError {
            // Ignore.
        } catch {
            toolsError = "Failed to load more: \(error.localizedDescription)"
        }
    }

    func loadSupplies(force: Bool = false) async {
        guard !isLoadingSupplies else { return }
        guard force || !didLoadSupplies else { return }
        isLoadingSupplies = true
        suppliesError = nil
        if force {
            suppliesOffset = 0
            hasMoreSupplies = true
        }
        defer {
            isLoadingSupplies = false
            didLoadSupplies = true
        }
        do {
            let fetched = try await SupplyService.shared.fetchPage(limit: SupplyService.pageSize, offset: suppliesOffset)
            supplies = fetched
            suppliesOffset = fetched.count
            hasMoreSupplies = fetched.count >= SupplyService.pageSize
        } catch is CancellationError {
            // Ignore cancellation.
        } catch {
            suppliesError = "Failed to load supplies: \(error.localizedDescription)"
        }
    }

    func loadMoreSupplies() async {
        guard hasMoreSupplies, !isLoadingMoreSupplies, !isLoadingSupplies else { return }
        isLoadingMoreSupplies = true
        defer { isLoadingMoreSupplies = false }
        do {
            let fetched = try await SupplyService.shared.fetchPage(limit: SupplyService.pageSize, offset: suppliesOffset)
            supplies.append(contentsOf: fetched)
            suppliesOffset += fetched.count
            hasMoreSupplies = fetched.count >= SupplyService.pageSize
        } catch is CancellationError {
            // Ignore.
        } catch {
            suppliesError = "Failed to load more: \(error.localizedDescription)"
        }
    }

    func setTools(_ tools: [Tool]) {
        self.tools = tools
        didLoadTools = true
        toolsOffset = tools.count
    }

    func setArchivedTools(_ tools: [Tool]) {
        archivedTools = tools
    }

    func loadArchivedTools(force: Bool = false) async {
        guard !isLoadingArchivedTools else { return }
        isLoadingArchivedTools = true
        toolsError = nil
        defer { isLoadingArchivedTools = false }
        do {
            let fetched = try await ToolService.shared.fetchPage(limit: 500, offset: 0, archivedOnly: true)
            archivedTools = fetched
        } catch is CancellationError {
            // Ignore cancellation.
        } catch {
            toolsError = "Failed to load archive: \(error.localizedDescription)"
        }
    }

    func setSupplies(_ supplies: [Supply]) {
        self.supplies = supplies
        didLoadSupplies = true
        suppliesOffset = supplies.count
    }
}

