import Foundation

// MARK: - Project / org / site scoping for task inventory pickers

enum TaskInventoryScope {

    /// Prefer the task’s project; otherwise infer from the site (location) object.
    static func resolvedProjectId(for task: TaskDetailed, store: Store = .shared) async -> UUID? {
        if let pid = task.projectId { return pid }
        if let lid = task.locationId {
            guard let obj = try? await store.object(id: lid), obj.isSite else { return nil }
            return obj.projectId
        }
        return nil
    }

    /// Display name for the scoped project (for banners).
    static func resolvedProjectTitle(for task: TaskDetailed, projectId: UUID, store: Store = .shared) async -> String {
        if task.projectId == projectId,
           let n = task.projectName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !n.isEmpty {
            return n
        }
        if let proj = try? await store.object(id: projectId) {
            return proj.name
        }
        return "Project"
    }

    /// Org that owns this task (`company_id` on the task row, or personal org).
    static func resolvedOrgId(for task: TaskDetailed, store: Store = .shared) async throws -> UUID {
        if let cid = task.companyId { return cid }
        return try await store.ensurePersonalOrgId()
    }

    /// Drops anything outside the task org; when the task has a scheduled **site** (`location_id`), keeps only items
    /// whose `meta.location_id` matches that site **or** whose latest `api.location` row has `site_id` matching.
    static func filterEligibleInventory(_ objects: [Obj], task: TaskDetailed, store: Store = .shared) async throws -> [Obj] {
        let orgId = try await resolvedOrgId(for: task, store: store)
        let base = objects.filter { $0.orgId == orgId }
        guard let siteId = task.locationId else {
            return base.sorted(by: InventoryManager.shared.inventorySort)
        }
        return try await filterObjectsToSite(base, siteId: siteId, store: store)
    }

    private static func filterObjectsToSite(_ objects: [Obj], siteId: UUID, store: Store) async throws -> [Obj] {
        let metaHits = objects.filter { $0.locationId == siteId }
        let rest = objects.filter { $0.locationId != siteId }
        var scanHits: [Obj] = []
        let chunkSize = 40
        var start = rest.startIndex
        while start < rest.endIndex {
            let end = rest.index(start, offsetBy: chunkSize, limitedBy: rest.endIndex) ?? rest.endIndex
            let chunk = Array(rest[start..<end])
            let allowedInChunk: Set<UUID> = try await withThrowingTaskGroup(of: (UUID, Bool).self) { group in
                for o in chunk {
                    group.addTask {
                        let loc = try? await store.currentLocation(objectId: o.id)
                        return (o.id, loc?.siteId == siteId)
                    }
                }
                var ids = Set<UUID>()
                for try await (id, ok) in group where ok {
                    ids.insert(id)
                }
                return ids
            }
            scanHits.append(contentsOf: chunk.filter { allowedInChunk.contains($0.id) })
            start = end
        }
        return (metaHits + scanHits).sorted(by: InventoryManager.shared.inventorySort)
    }
}
