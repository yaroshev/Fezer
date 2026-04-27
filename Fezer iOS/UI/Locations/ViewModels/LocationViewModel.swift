import Foundation
import SwiftUI

// MARK: - Location View Model
@MainActor
final class LocationViewModel: ObservableObject {
    @Published var locations: [LocationWithProgress] = []
    @Published var rootNodes: [LocationTreeNode] = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var selectedLocationId: UUID?
    @Published var expandedIds: Set<UUID> = []
    @Published var selectedForBulk: Set<UUID> = []
    @Published var searchText = ""
    @Published var filterType: LocationType?
    @Published var generationProgress: Double?

    let projectId: UUID
    let companyId: UUID

    private let service = LocationService.shared

    init(projectId: UUID, companyId: UUID) {
        self.projectId = projectId
        self.companyId = companyId
    }

    // MARK: - Computed

    var selectedLocation: LocationWithProgress? {
        guard let id = selectedLocationId else { return nil }
        return locations.first { $0.id == id }
    }

    var filteredNodes: [LocationTreeNode] {
        if searchText.isEmpty && filterType == nil {
            return rootNodes
        }
        return rootNodes.compactMap { filterNode($0) }
    }

    var projectProgress: Double {
        let total = locations.filter { $0.parentLocationId == nil }.reduce(0) { $0 + $1.totalTasks }
        let completed = locations.filter { $0.parentLocationId == nil }.reduce(0) { $0 + $1.completedTasks }
        guard total > 0 else { return 0 }
        return Double(completed) / Double(total) * 100
    }

    var flatVisibleLocations: [LocationWithProgress] {
        var result: [LocationWithProgress] = []
        for node in filteredNodes {
            flattenNode(node, into: &result)
        }
        return result
    }

    // MARK: - Load

    func load() async {
        isLoading = true
        error = nil

        do {
            let fetched = try await service.fetchLocationsWithProgress(projectId: projectId)
            locations = fetched
            rootNodes = buildTree(from: fetched)
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Quick Add (with range parsing)
    // Supports: "Units 101-110", "Floor 1, Floor 2, Floor 3", "Rooms A, B, C"
    // Creates all parsed names under the given parent.

    /// Returns ids of created locations, in creation order.
    func quickAdd(input: String, type: LocationType, parentId: UUID?) async -> [UUID] {
        let names = parseLocationInput(input)
        guard !names.isEmpty else { return [] }
        guard let userId = AuthManager.shared.currentUser?.id else { return [] }

        let baseOrder = locations
            .filter { $0.parentLocationId == parentId }
            .map(\.sortOrder)
            .max() ?? -1

        var createdIds: [UUID] = []
        for (i, name) in names.enumerated() {
            let location = Location(
                projectId: projectId,
                companyId: companyId,
                parentLocationId: parentId,
                name: name,
                locationType: type,
                sortOrder: baseOrder + 1 + i,
                createdBy: userId
            )

            do {
                let saved = try await service.createLocation(location)
                createdIds.append(saved.id)
            } catch {
                self.error = error.localizedDescription
            }
        }

        if let parentId = parentId {
            expandedIds.insert(parentId)
        }
        await load()
        return createdIds
    }

    // MARK: - Generate Structure

    func generateStructure(
        parentType: LocationType,
        parentPrefix: String,
        parentCount: Int,
        parentStart: Int,
        addChildren: Bool,
        childType: LocationType,
        childPrefix: String,
        childCountPerParent: Int,
        childStart: Int,
        numberingStyle: ChildNumberingStyle,
        underParentId: UUID?
    ) async -> Int {
        guard let userId = AuthManager.shared.currentUser?.id else { return 0 }

        let total = parentCount + (addChildren ? parentCount * childCountPerParent : 0)
        generationProgress = 0

        let baseOrder = locations
            .filter { $0.parentLocationId == underParentId }
            .map(\.sortOrder)
            .max() ?? -1

        let multiplier: Int = {
            guard addChildren else { return 10 }
            let maxNum = childStart + childCountPerParent - 1
            var m = 10
            while m <= maxNum { m *= 10 }
            return m
        }()

        var created = 0
        var globalChildIndex = 0

        for i in 0..<parentCount {
            let parentNum = parentStart + i
            let parentName = parentPrefix.isEmpty ? "\(parentNum)" : "\(parentPrefix) \(parentNum)"

            let parentLoc = Location(
                projectId: projectId,
                companyId: companyId,
                parentLocationId: underParentId,
                name: parentName,
                locationType: parentType,
                sortOrder: baseOrder + 1 + i,
                createdBy: userId
            )

            do {
                let _ = try await service.createLocation(parentLoc)
                created += 1
                generationProgress = Double(created) / Double(total)

                if addChildren {
                    expandedIds.insert(parentLoc.id)

                    for j in 0..<childCountPerParent {
                        let childNum: Int
                        switch numberingStyle {
                        case .floorBased:
                            childNum = parentNum * multiplier + childStart + j
                        case .restart:
                            childNum = childStart + j
                        case .sequential:
                            childNum = childStart + globalChildIndex
                            globalChildIndex += 1
                        }

                        let childName = childPrefix.isEmpty ? "\(childNum)" : "\(childPrefix) \(childNum)"
                        let childLoc = Location(
                            projectId: projectId,
                            companyId: companyId,
                            parentLocationId: parentLoc.id,
                            name: childName,
                            locationType: childType,
                            sortOrder: j,
                            createdBy: userId
                        )

                        do {
                            let _ = try await service.createLocation(childLoc)
                            created += 1
                            generationProgress = Double(created) / Double(total)
                        } catch {
                            self.error = error.localizedDescription
                        }
                    }
                }
            } catch {
                self.error = error.localizedDescription
            }
        }

        if let underParentId {
            expandedIds.insert(underParentId)
        }

        generationProgress = nil
        await load()
        return created
    }

    // MARK: - Single Create

    func createLocation(
        name: String,
        code: String? = nil,
        type: LocationType,
        parentId: UUID? = nil,
        drawingId: UUID? = nil,
        geometryX: Double? = nil,
        geometryY: Double? = nil
    ) async {
        guard let userId = AuthManager.shared.currentUser?.id else { return }

        let maxOrder = locations
            .filter { $0.parentLocationId == parentId }
            .map(\.sortOrder)
            .max() ?? -1

        let location = Location(
            projectId: projectId,
            companyId: companyId,
            parentLocationId: parentId,
            name: name,
            code: code,
            locationType: type,
            sortOrder: maxOrder + 1,
            drawingId: drawingId,
            geometryX: geometryX,
            geometryY: geometryY,
            createdBy: userId
        )

        do {
            let _ = try await service.createLocation(location)
            if let parentId = parentId {
                expandedIds.insert(parentId)
            }
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func updateLocation(id: UUID, update: LocationUpdate) async {
        do {
            let _ = try await service.updateLocation(id: id, update: update)
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deleteLocation(id: UUID) async {
        do {
            try await service.deleteLocation(id: id)
            if selectedLocationId == id { selectedLocationId = nil }
            selectedForBulk.remove(id)
            expandedIds.remove(id)
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: - Pin to Drawing

    func pinLocation(id: UUID, drawingId: UUID, x: Double, y: Double) async {
        let update = LocationUpdate(
            drawingId: drawingId,
            geometryX: x,
            geometryY: y,
            geometryType: "point"
        )
        await updateLocation(id: id, update: update)
    }

    // MARK: - Selection

    func toggleExpanded(_ id: UUID) {
        if expandedIds.contains(id) {
            expandedIds.remove(id)
        } else {
            expandedIds.insert(id)
        }
    }

    func expandAll() {
        expandedIds = Set(locations.filter { $0.hasChildren }.map(\.id))
    }

    func collapseAll() {
        expandedIds.removeAll()
    }

    func toggleBulkSelection(_ id: UUID) {
        if selectedForBulk.contains(id) {
            selectedForBulk.remove(id)
        } else {
            selectedForBulk.insert(id)
        }
    }

    func selectAllChildren(of parentId: UUID) {
        let childIds = descendants(of: parentId).map(\.id)
        selectedForBulk.formUnion(childIds)
    }

    func clearBulkSelection() {
        selectedForBulk.removeAll()
    }

    // MARK: - Bulk Task Generation

    func bulkCreateTasks(
        title: String,
        description: String? = nil,
        categoryId: UUID? = nil,
        priority: FezerTaskPriority = .medium,
        assignedTo: UUID? = nil,
        dueDate: Date? = nil
    ) async throws -> [UUID] {
        guard !selectedForBulk.isEmpty else { return [] }

        let ids = try await service.bulkCreateTasksForLocations(
            locationIds: Array(selectedForBulk),
            title: title,
            description: description,
            categoryId: categoryId,
            projectId: projectId,
            companyId: companyId,
            priority: priority,
            assignedTo: assignedTo,
            dueDate: dueDate
        )

        await load()
        return ids
    }

    // MARK: - Input Parsing

    /// Parses user input into location names.
    /// "Units 101-105" → ["Unit 101", "Unit 102", "Unit 103", "Unit 104", "Unit 105"]
    /// "Floor 1, Floor 2, Floor 3" → ["Floor 1", "Floor 2", "Floor 3"]
    /// "A, B, C" → ["A", "B", "C"]
    /// "Rooms 1-3, 5, 7-9" → ["Room 1", "Room 2", "Room 3", "Room 5", "Room 7", "Room 8", "Room 9"]
    func parseLocationInput(_ input: String) -> [String] {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }

        // Try range pattern: "Prefix Start-End" e.g. "Units 101-110" or "Floor 1-5"
        let rangePattern = /^(.+?)\s+(\d+)\s*[-–—]\s*(\d+)$/
        if let match = trimmed.wholeMatch(of: rangePattern),
           let start = Int(match.2),
           let end = Int(match.3),
           start <= end,
           end - start < 500 {
            var prefix = String(match.1)
            // Depluralize simple cases
            if prefix.hasSuffix("s") && !prefix.hasSuffix("ss") {
                prefix = String(prefix.dropLast())
            }
            return (start...end).map { "\(prefix) \($0)" }
        }

        // Comma-separated: "Floor 1, Floor 2, Floor 3" or "A, B, C"
        let parts = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count > 1 {
            // Check if parts are mixed: some have ranges
            var result: [String] = []
            for part in parts {
                let subResult = parseLocationInput(part)
                if subResult.isEmpty {
                    result.append(part)
                } else {
                    result.append(contentsOf: subResult)
                }
            }
            return result
        }

        // Single standalone number — try "N-M" bare range
        let bareRange = /^(\d+)\s*[-–—]\s*(\d+)$/
        if let match = trimmed.wholeMatch(of: bareRange),
           let start = Int(match.1),
           let end = Int(match.2),
           start <= end,
           end - start < 500 {
            return (start...end).map { "\($0)" }
        }

        // Single name
        return [trimmed]
    }

    // MARK: - Duplicate Children to Siblings

    /// Copies all child locations from `sourceId` to every sibling of the same type.
    /// Auto-adjusts numbering when source/target have trailing numbers
    /// (e.g., Floor 1 children "Unit 101-129" → Floor 2 gets "Unit 201-229").
    func duplicateChildrenToSiblings(sourceId: UUID) async -> Int {
        guard let source = locations.first(where: { $0.id == sourceId }) else { return 0 }
        guard let userId = AuthManager.shared.currentUser?.id else { return 0 }

        let children = locations
            .filter { $0.parentLocationId == sourceId }
            .sorted { $0.sortOrder < $1.sortOrder }
        guard !children.isEmpty else { return 0 }

        let siblings = locations.filter {
            $0.parentLocationId == source.parentLocationId
                && $0.id != sourceId
                && $0.locationType == source.locationType
        }
        guard !siblings.isEmpty else { return 0 }

        let sourceNumber = trailingNumber(from: source.name)
        var created = 0

        for sibling in siblings {
            let existingChildren = locations.filter { $0.parentLocationId == sibling.id }
            guard existingChildren.isEmpty else { continue }

            let siblingNumber = trailingNumber(from: sibling.name)
            let baseOrder = locations
                .filter { $0.parentLocationId == sibling.id }
                .map(\.sortOrder)
                .max() ?? -1

            for (i, child) in children.enumerated() {
                let adjustedName = adjustName(
                    child.name,
                    fromParentNumber: sourceNumber,
                    toParentNumber: siblingNumber
                )

                let loc = Location(
                    projectId: projectId,
                    companyId: companyId,
                    parentLocationId: sibling.id,
                    name: adjustedName,
                    locationType: child.locationTypeEnum,
                    sortOrder: baseOrder + 1 + i,
                    createdBy: userId
                )

                do {
                    let _ = try await service.createLocation(loc)
                    created += 1
                } catch {
                    self.error = error.localizedDescription
                }
            }
            expandedIds.insert(sibling.id)
        }

        await load()
        return created
    }

    /// Extracts trailing number from a name. "Floor 3" → 3, "Level 10" → 10
    private func trailingNumber(from name: String) -> Int? {
        let pattern = /(\d+)\s*$/
        if let match = name.firstMatch(of: pattern), let n = Int(match.1) {
            return n
        }
        return nil
    }

    /// Adjusts child names based on parent numbering.
    /// "Unit 101" with sourceParent=1, targetParent=3 → "Unit 301"
    private func adjustName(_ name: String, fromParentNumber: Int?, toParentNumber: Int?) -> String {
        guard let from = fromParentNumber, let to = toParentNumber, from != to else { return name }

        let pattern = /^(.*?)(\d+)(.*)$/
        guard let match = name.wholeMatch(of: pattern), let childNum = Int(match.2) else { return name }

        let prefix = String(match.1)
        let suffix = String(match.3)
        let numStr = String(match.2)

        let digits = numStr.count
        if digits >= 2 {
            let leadDigits = String(numStr.prefix(String(from).count))
            if let lead = Int(leadDigits), lead == from {
                let rest = String(numStr.dropFirst(String(from).count))
                let newNum = "\(to)\(rest)"
                return "\(prefix)\(newNum)\(suffix)"
            }
        }

        let diff = to - from
        return "\(prefix)\(childNum + diff)\(suffix)"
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

    // MARK: - Helpers

    private func filterNode(_ node: LocationTreeNode) -> LocationTreeNode? {
        let matchesSearch = searchText.isEmpty ||
            node.location.name.localizedCaseInsensitiveContains(searchText) ||
            (node.location.code?.localizedCaseInsensitiveContains(searchText) ?? false)

        let matchesType = filterType == nil || node.location.locationTypeEnum == filterType

        let filteredChildren = node.children.compactMap { filterNode($0) }

        if (matchesSearch && matchesType) || !filteredChildren.isEmpty {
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
        let directChildren = locations.filter { $0.parentLocationId == parentId }
        var result = directChildren
        for child in directChildren {
            result.append(contentsOf: descendants(of: child.id))
        }
        return result
    }

    func breadcrumb(for locationId: UUID) -> [LocationWithProgress] {
        var chain: [LocationWithProgress] = []
        var currentId: UUID? = locationId
        while let id = currentId, let loc = locations.first(where: { $0.id == id }) {
            chain.insert(loc, at: 0)
            currentId = loc.parentLocationId
        }
        return chain
    }

    // MARK: - Drawings

    @Published var drawingsCache: [UUID: [LocationDrawing]] = [:]
    @Published var isUploadingDrawing = false

    func loadDrawings(for locationId: UUID) async {
        do {
            let drawings = try await service.fetchDrawings(locationId: locationId)
            drawingsCache[locationId] = drawings
        } catch {
            self.error = error.localizedDescription
        }
    }

    func uploadDrawing(locationId: UUID, data: Data, fileName: String) async {
        guard let userId = AuthManager.shared.currentUser?.id else { return }
        isUploadingDrawing = true
        do {
            let _ = try await service.uploadDrawing(
                locationId: locationId,
                imageData: data,
                fileName: fileName,
                uploadedBy: userId
            )
            await loadDrawings(for: locationId)
        } catch {
            self.error = error.localizedDescription
        }
        isUploadingDrawing = false
    }

    func deleteDrawing(id: UUID, locationId: UUID) async {
        do {
            try await service.deleteDrawing(id: id)
            await loadDrawings(for: locationId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signedURL(for path: String) async -> URL? {
        do {
            let storage = SupabaseService.shared.supabaseClient.storage
            let url = try await storage.from("photos").createSignedURL(path: path, expiresIn: 3600)
            return url
        } catch {
            return nil
        }
    }
}
