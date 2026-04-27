import Foundation
import SwiftUI

/// One row in the combined project + location outline (task location picker).
struct LocationOutlineItem: Identifiable {
    enum Kind {
        case project(id: UUID, name: String, subtitle: String?)
        case loadingProject(projectId: UUID)
        case emptyProject(projectId: UUID)
        case location(LocationWithProgress, displayDepth: Int)
    }

    let id: String
    let kind: Kind
}

/// Drives the location-tree picker that lets users browse a project's
/// location hierarchy, multi-select (with range support), and generate
/// structured checklist items from the selection.
@MainActor
final class LocationChecklistPickerViewModel: ObservableObject {

    // MARK: - Inputs

    let taskId: UUID
    let defaultProjectId: UUID?
    let companyId: UUID?
    /// All projects as collapsible roots; locations load when expanded (task schedule picker).
    let showsProjectRoots: Bool

    // MARK: - Published State

    @Published var projects: [Obj] = []
    @Published var selectedProjectId: UUID?
    @Published var locations: [LocationWithProgress] = []
    @Published var rootNodes: [LocationTreeNode] = []
    @Published var expandedIds: Set<UUID> = []
    @Published var expandedProjectIds: Set<UUID> = []
    @Published var projectLocationTrees: [UUID: [LocationTreeNode]] = [:]
    @Published private(set) var locationIndex: [UUID: LocationWithProgress] = [:]
    @Published var loadingProjectIds: Set<UUID> = []
    @Published var selectedIds: Set<UUID> = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var searchText = ""

    /// Anchor for range-selection (shift-tap equivalent).
    private var lastTappedId: UUID?

    // MARK: - Services

    private let locationService = LocationService.shared

    // MARK: - Init

    init(taskId: UUID, projectId: UUID?, companyId: UUID?, showsProjectRoots: Bool = false) {
        self.taskId = taskId
        self.defaultProjectId = projectId
        self.companyId = companyId
        self.showsProjectRoots = showsProjectRoots
        self.selectedProjectId = showsProjectRoots ? nil : projectId
    }

    // MARK: - Computed

    var selectedProject: Obj? {
        guard let id = selectedProjectId else { return nil }
        return projects.first { $0.id == id }
    }

    /// Project that should own a newly created site (task’s project when browsing all projects, or the selected project in single-project mode).
    func targetProjectIdForNewLocation() -> UUID? {
        if showsProjectRoots {
            return defaultProjectId
        }
        return selectedProjectId
    }

    /// Reload trees after creating a location elsewhere (e.g. task picker add flow).
    func invalidateAndReloadProject(projectId: UUID) async {
        projectLocationTrees[projectId] = nil
        await ensureLocationsLoaded(for: projectId)
        if !showsProjectRoots, selectedProjectId == projectId {
            await loadLocations()
        }
    }

    var selectionCount: Int { selectedIds.count }

    var filteredNodes: [LocationTreeNode] {
        if searchText.isEmpty { return rootNodes }
        return rootNodes.compactMap { filterNode($0) }
    }

    /// Flat ordered list of visible locations (respects expand/collapse + search). Used for range select.
    var flatVisibleLocations: [LocationWithProgress] {
        if showsProjectRoots {
            return outlineItems().compactMap {
                if case .location(let loc, _) = $0.kind { return loc }
                return nil
            }
        }
        var result: [LocationWithProgress] = []
        for node in filteredNodes {
            flattenNode(node, into: &result)
        }
        return result
    }

    /// Project headers + locations for the all-projects picker.
    func outlineItems() -> [LocationOutlineItem] {
        guard showsProjectRoots else { return [] }
        var items: [LocationOutlineItem] = []
        let sortedProjects = projects.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        for project in sortedProjects {
            let pid = project.id
            if !searchText.isEmpty, projectLocationTrees[pid] != nil, filteredRoots(for: pid).isEmpty {
                continue
            }
            let expanded = expandedProjectIds.contains(pid)
            items.append(
                LocationOutlineItem(
                    id: "p-\(pid.uuidString)",
                    kind: .project(id: pid, name: project.name, subtitle: project.projectLocation)
                )
            )
            guard expanded else { continue }

            if loadingProjectIds.contains(pid) && projectLocationTrees[pid] == nil {
                items.append(
                    LocationOutlineItem(id: "load-\(pid.uuidString)", kind: .loadingProject(projectId: pid))
                )
                continue
            }

            let roots = filteredRoots(for: pid)
            if roots.isEmpty {
                items.append(
                    LocationOutlineItem(id: "empty-\(pid.uuidString)", kind: .emptyProject(projectId: pid))
                )
                continue
            }
            appendFlattenedOutline(roots, baseDepth: 1, into: &items)
        }
        return items
    }

    // MARK: - Load Projects

    func loadProjects() async {
        projects = ((try? await Store.shared.projects()) ?? []).filter(\.isProjectActive)
    }

    /// Loads every project’s tree so search can filter across the account.
    func loadAllProjectLocationsForSearch() async {
        guard showsProjectRoots, !searchText.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            for p in projects {
                group.addTask { await self.ensureLocationsLoaded(for: p.id) }
            }
        }
    }

    // MARK: - Load Locations

    func loadLocations() async {
        guard let projectId = selectedProjectId else { return }
        isLoading = true
        error = nil
        do {
            let fetched = try await locationService.fetchLocationsWithProgress(projectId: projectId)
            locations = fetched
            mergeIntoLocationIndex(fetched)
            rootNodes = buildTree(from: fetched)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func selectProject(_ id: UUID) {
        selectedProjectId = id
        selectedIds.removeAll()
        lastTappedId = nil
        expandedIds.removeAll()
        locationIndex.removeAll()
        projectLocationTrees.removeAll()
        Task { await loadLocations() }
    }

    func toggleProjectExpanded(_ projectId: UUID) {
        if expandedProjectIds.contains(projectId) {
            expandedProjectIds.remove(projectId)
        } else {
            expandedProjectIds.insert(projectId)
            Task { await ensureLocationsLoaded(for: projectId) }
        }
    }

    func ensureLocationsLoaded(for projectId: UUID) async {
        guard projectLocationTrees[projectId] == nil else { return }
        loadingProjectIds.insert(projectId)
        error = nil
        defer { loadingProjectIds.remove(projectId) }
        do {
            let fetched = try await locationService.fetchLocationsWithProgress(projectId: projectId)
            mergeIntoLocationIndex(fetched)
            projectLocationTrees[projectId] = buildTree(from: fetched)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func mergeIntoLocationIndex(_ fetched: [LocationWithProgress]) {
        for loc in fetched {
            locationIndex[loc.id] = loc
        }
    }

    // MARK: - Expand / Collapse

    func toggleExpanded(_ id: UUID) {
        if expandedIds.contains(id) {
            expandedIds.remove(id)
        } else {
            expandedIds.insert(id)
        }
    }

    func expandAll() async {
        if showsProjectRoots {
            expandedProjectIds = Set(projects.map(\.id))
            for p in projects {
                await ensureLocationsLoaded(for: p.id)
            }
            expandedIds = Set(locationIndex.values.filter(\.hasChildren).map(\.id))
        } else {
            expandedIds = Set(locations.filter { $0.hasChildren }.map(\.id))
        }
    }

    func collapseAll() {
        if showsProjectRoots {
            expandedProjectIds.removeAll()
        }
        expandedIds.removeAll()
    }

    // MARK: - Selection

    func toggleSelection(_ id: UUID) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
        lastTappedId = id
    }

    /// Range-select from the last tapped item to `targetId` in display order.
    func rangeSelect(to targetId: UUID) {
        let ordered = flatVisibleLocations
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetId }) else { return }
        let lastIndex = lastTappedId.flatMap { lid in ordered.firstIndex(where: { $0.id == lid }) } ?? 0
        let lo = min(lastIndex, targetIndex)
        let hi = max(lastIndex, targetIndex)
        let rangeIds = Set(ordered[lo...hi].map(\.id))
        selectedIds.formUnion(rangeIds)
        lastTappedId = targetId
    }

    func selectAllChildren(of parentId: UUID) {
        let childIds = descendants(of: parentId).map(\.id)
        selectedIds.formUnion(childIds)
        selectedIds.insert(parentId)
    }

    func deselectAllChildren(of parentId: UUID) {
        let childIds = Set(descendants(of: parentId).map(\.id))
        selectedIds.subtract(childIds)
        selectedIds.remove(parentId)
    }

    func selectAllLocationsAsync() async {
        if showsProjectRoots {
            for p in projects {
                await ensureLocationsLoaded(for: p.id)
            }
            selectedIds = Set(locationIndex.keys)
        } else {
            selectedIds = Set(locations.map(\.id))
        }
    }

    func clearSelection() {
        selectedIds.removeAll()
        lastTappedId = nil
    }

    /// Primary location for task schedule assignment when one or more rows are selected.
    /// Uses tree order (project name, then location hierarchy); the first selected wins.
    func assignableSingleSelection() -> (projectId: UUID, locationId: UUID)? {
        guard !selectedIds.isEmpty else { return nil }
        let ordered = orderedSelectedLocationsForAssignment()
        if let first = ordered.first {
            return (first.projectId, first.id)
        }
        if let id = selectedIds.sorted().first, let loc = locationIndex[id] {
            return (loc.projectId, id)
        }
        return nil
    }

    private func orderedSelectedLocationsForAssignment() -> [LocationWithProgress] {
        if showsProjectRoots {
            var result: [LocationWithProgress] = []
            let sortedProjects = projects.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            for project in sortedProjects {
                let pid = project.id
                guard let roots = projectLocationTrees[pid], !roots.isEmpty else { continue }
                for root in roots {
                    collectSelected(root, into: &result)
                }
            }
            return result
        }
        return treeOrderedSelection()
    }

    // MARK: - Generate Checklist Items

    /// Builds `TaskChecklistItem` instances from the selected locations,
    /// ordered by tree depth and sort order. Each item's text is the
    /// full breadcrumb path so the user sees exactly which location it maps to.
    func generateChecklistItems(startingSortOrder: Int) -> [TaskChecklistItem] {
        let ordered = treeOrderedSelection()
        return ordered.enumerated().map { offset, loc in
            let path = breadcrumbPath(for: loc.id)
            return TaskChecklistItem(
                taskId: taskId,
                itemText: path,
                sortOrder: startingSortOrder + offset
            )
        }
    }

    // MARK: - Tree Building

    private func buildTree(from locations: [LocationWithProgress]) -> [LocationTreeNode] {
        let byParent = Dictionary(grouping: locations) { $0.parentLocationId }
        return buildChildren(parentId: nil, lookup: byParent, depth: 0)
    }

    private func buildChildren(
        parentId: UUID?,
        lookup: [UUID?: [LocationWithProgress]],
        depth: Int
    ) -> [LocationTreeNode] {
        guard let children = lookup[parentId] else { return [] }
        return children
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { loc in
                let childNodes = buildChildren(parentId: loc.id, lookup: lookup, depth: depth + 1)
                return LocationTreeNode(location: loc, children: childNodes, depth: depth)
            }
    }

    private func filteredRoots(for projectId: UUID) -> [LocationTreeNode] {
        let roots = projectLocationTrees[projectId] ?? []
        if searchText.isEmpty { return roots }
        return roots.compactMap { filterNode($0) }
    }

    private func appendFlattenedOutline(
        _ nodes: [LocationTreeNode],
        baseDepth: Int,
        into items: inout [LocationOutlineItem]
    ) {
        for node in nodes {
            let loc = node.location
            let displayDepth = baseDepth + node.depth
            items.append(
                LocationOutlineItem(
                    id: "l-\(loc.id.uuidString)",
                    kind: .location(loc, displayDepth: displayDepth)
                )
            )
            if expandedIds.contains(loc.id) {
                appendFlattenedOutline(node.children, baseDepth: baseDepth, into: &items)
            }
        }
    }

    // MARK: - Helpers

    private func filterNode(_ node: LocationTreeNode) -> LocationTreeNode? {
        let matches = node.location.name.localizedCaseInsensitiveContains(searchText)
            || (node.location.code?.localizedCaseInsensitiveContains(searchText) ?? false)
        let filteredChildren = node.children.compactMap { filterNode($0) }
        if matches || !filteredChildren.isEmpty {
            return LocationTreeNode(
                location: node.location,
                children: filteredChildren,
                depth: node.depth
            )
        }
        return nil
    }

    private func flattenNode(_ node: LocationTreeNode, into result: inout [LocationWithProgress]) {
        result.append(node.location)
        if expandedIds.contains(node.location.id) {
            for child in node.children {
                flattenNode(child, into: &result)
            }
        }
    }

    private func descendants(of parentId: UUID) -> [LocationWithProgress] {
        let direct = locationIndex.values.filter { $0.parentLocationId == parentId }
        var result = Array(direct)
        for child in direct {
            result.append(contentsOf: descendants(of: child.id))
        }
        return result
    }

    /// Returns selected locations in tree traversal order.
    private func treeOrderedSelection() -> [LocationWithProgress] {
        var result: [LocationWithProgress] = []
        for node in rootNodes {
            collectSelected(node, into: &result)
        }
        return result
    }

    private func collectSelected(_ node: LocationTreeNode, into result: inout [LocationWithProgress]) {
        if selectedIds.contains(node.location.id) {
            result.append(node.location)
        }
        for child in node.children {
            collectSelected(child, into: &result)
        }
    }

    /// Full breadcrumb path for a location: "Building A > Floor 3 > Unit 305".
    func breadcrumbPath(for locationId: UUID) -> String {
        var chain: [String] = []
        var currentId: UUID? = locationId
        while let id = currentId, let loc = locationIndex[id] {
            chain.insert(loc.name, at: 0)
            currentId = loc.parentLocationId
        }
        return chain.joined(separator: " > ")
    }

    func depthForLocation(_ id: UUID) -> Int {
        var depth = 0
        var currentId: UUID? = locationIndex[id]?.parentLocationId
        while let pid = currentId {
            depth += 1
            currentId = locationIndex[pid]?.parentLocationId
        }
        return depth
    }
}
