import Foundation
import UIKit
import Supabase

class ToolService: ObservableObject {
    static let shared = ToolService()

    private let supabase = SupabaseService.shared.supabaseClient
    private let store = Store.shared

    static let pageSize = 50

    private init() {}

    // MARK: - Fetch

    func fetchPage(limit: Int = pageSize, offset: Int = 0, archivedOnly: Bool = false) async throws -> [Obj] {
        try await store.objects(type: .tool, excludeArchived: !archivedOnly, limit: limit, offset: offset)
    }

    func fetchAll(archivedOnly: Bool = false) async throws -> [Obj] {
        try await fetchPage(limit: 1000, offset: 0, archivedOnly: archivedOnly)
    }

    func fetch(byId toolId: UUID) async throws -> Obj? {
        try await store.object(id: toolId)
    }

    func fetch(byQRCode qrCode: String) async throws -> Obj? {
        try await store.object(qrCode: qrCode, type: .tool)
    }

    func fetch(for projectId: UUID) async throws -> [Obj] {
        try await store.objectsVia(predicate: .assignedToProject, targetId: projectId, type: .tool)
    }

    func fetchAssigned(to userId: UUID) async throws -> [Obj] {
        try await store.objectsVia(predicate: .assignedTo, targetId: userId, type: .tool)
    }

    // MARK: - Mutate

    func duplicate(_ source: Obj) async throws -> Obj {
        var copy = Obj.tool(name: source.name, orgId: source.orgId,
            category: source.categoryName, tagNames: source.tagNames,
            purchasePrice: source.purchasePrice, serialNumber: source.serialNumber,
            imageUrl: source.imageUrl, bundleId: source.bundleId, bundleName: source.bundleName,
            createdBy: await currentUserId())
        return try await add(&copy)
    }

    func add(_ obj: inout Obj) async throws -> Obj {
        if obj.createdBy == nil { obj = Obj(id: obj.id, orgId: obj.orgId, type: obj.type, name: obj.name, status: obj.status, meta: obj.meta, createdBy: await currentUserId(), createdAt: obj.createdAt) }
        try await store.insert(obj)
        guard let inserted = try await store.object(id: obj.id) else { throw ToolServiceError.invalidData }
        try await logEvent(objectId: inserted.id, orgId: inserted.orgId, type: "created", actorId: inserted.createdBy ?? UUID(), notes: "Added to inventory")
        return inserted
    }

    func addBatch(_ tools: [Obj], tagIdsPerIndex: [[UUID]] = []) async throws -> [Obj] {
        guard !tools.isEmpty else { return [] }
        var results: [Obj] = []
        results.reserveCapacity(tools.count)
        for base in tools {
            var draft = base
            results.append(try await add(&draft))
        }
        _ = tagIdsPerIndex
        return results
    }

    func update(_ obj: Obj) async throws -> Obj {
        try await store.update(obj)
        guard let updated = try await store.object(id: obj.id) else { throw ToolServiceError.invalidData }
        return updated
    }

    func archive(_ obj: Obj, reason: ToolArchiveReason) async throws {
        var archived = obj
        archived.archivedAt = Date()
        archived.archiveReason = reason.rawValue
        archived.status = V2ObjectStatus.archived.rawValue
        try await store.update(archived)
        try await logEvent(objectId: obj.id, orgId: obj.orgId, type: "state_change", actorId: await currentUserId(), notes: "Archived: \(reason.displayName)")
    }

    func unarchive(_ obj: Obj) async throws {
        var restored = obj
        restored.itemStatus = .available
        restored.archivedAt = nil
        restored.archiveReason = nil
        try await store.update(restored)
        try await logEvent(objectId: obj.id, orgId: obj.orgId, type: "state_change", actorId: await currentUserId(), notes: "Restored from archive")
    }

    func delete(_ obj: Obj) async throws {
        try await store.delete(objectId: obj.id)
    }

    // MARK: - Checkout / Checkin

    func checkOut(_ obj: Obj, to userId: UUID, notes: String? = nil) async throws -> Obj {
        guard obj.isAvailable else { throw ToolServiceError.alreadyCheckedOut }
        var draft = obj
        draft.itemStatus = .checkedOut
        draft.assignedTo = userId
        do {
            guard let checkedOut = try await store.checkoutIfAvailable(draft) else {
                throw ToolServiceError.alreadyCheckedOut
            }
            try await store.insert(
                RelationshipRecord(subjectId: obj.id, predicate: .assignedTo, targetId: userId, orgId: obj.orgId, createdBy: userId)
            )
            let project = await currentProject()
            try await logEvent(objectId: obj.id, orgId: obj.orgId, type: "checkout", actorId: userId, notes: notes, projectId: project?.id)
            return checkedOut
        } catch {
            let ns = error as NSError
            if ns.localizedDescription.contains("0 rows")
                || ns.localizedDescription.lowercased().contains("no rows")
                || ns.localizedDescription.contains("PGRST116") {
                throw ToolServiceError.alreadyCheckedOut
            }
            throw error
        }
    }

    func checkIn(_ obj: Obj, by userId: UUID, notes: String? = nil) async throws -> Obj {
        let project = await currentProject()
        var draft = obj
        draft.itemStatus = .available
        draft.assignedTo = nil
        let result = try await update(draft)
        try await store.closeActiveEdges(subjectId: obj.id, predicate: .assignedTo)
        try await logEvent(objectId: obj.id, orgId: obj.orgId, type: "checkin", actorId: userId, notes: notes, projectId: project?.id)
        return result
    }

    func transfer(_ obj: Obj, from: UUID, to: UUID, notes: String? = nil) async throws -> Obj {
        var draft = obj
        draft.assignedTo = to
        let result = try await update(draft)
        try await store.closeActiveEdges(subjectId: obj.id, predicate: .assignedTo)
        try await store.insert(
            RelationshipRecord(subjectId: obj.id, predicate: .assignedTo, targetId: to, orgId: obj.orgId, createdBy: to)
        )
        try await logEvent(objectId: obj.id, orgId: obj.orgId, type: "transfer", actorId: to, notes: notes ?? "Transferred")
        return result
    }

    /// Append-only `api.location` for this object (last known **physical** placement) plus a `location_recorded` event.
    func recordManualPlacement(
        for obj: Obj,
        label: String,
        latitude: Double?,
        longitude: Double?,
        projectId: UUID?,
        notes: String? = nil,
        evidencePhotoURL: String? = nil,
        placementContext: String = "manual"
    ) async throws {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ToolServiceError.invalidData }
        let userId = await currentUserId()
        let loc = Loc(
            objectId: obj.id,
            orgId: obj.orgId,
            lat: latitude,
            lng: longitude,
            label: trimmed,
            siteId: nil,
            source: .manual,
            recordedBy: userId,
            recordedAt: .now
        )
        try await store.insert(loc)
        try await store.insert(Evt(
            objectId: obj.id,
            orgId: obj.orgId,
            type: EventRecord.locationRecorded,
            actorId: userId,
            payload: .compact([
                "notes": .from(notes),
                "project_id": .from(projectId),
                "action_raw": .string(ToolAction.locationRecorded.rawValue),
                "placement_context": .string(placementContext),
                "evidence_photo_url": .from(evidencePhotoURL),
            ]),
            occurredAt: .now
        ))
    }

    /// Intended future placement (`source: planned`). Does not replace the physical pin from `currentLocation`.
    func recordPlannedPlacement(
        for obj: Obj,
        label: String,
        latitude: Double?,
        longitude: Double?,
        projectId: UUID?,
        neededBy: Date?,
        assigneeNote: String?,
        notes: String? = nil
    ) async throws {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ToolServiceError.invalidData }
        let userId = await currentUserId()
        let loc = Loc(
            objectId: obj.id,
            orgId: obj.orgId,
            lat: latitude,
            lng: longitude,
            label: trimmed,
            siteId: nil,
            source: .planned,
            recordedBy: userId,
            recordedAt: .now
        )
        try await store.insert(loc)
        try await store.insert(Evt(
            objectId: obj.id,
            orgId: obj.orgId,
            type: EventRecord.locationRecorded,
            actorId: userId,
            payload: .compact([
                "notes": .from(notes),
                "project_id": .from(projectId),
                "action_raw": .string(ToolAction.locationRecorded.rawValue),
                "placement_context": .string("planned"),
                "needed_by": .from(neededBy),
                "assignee_note": .from(assigneeNote.flatMap { s in
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    return t.isEmpty ? nil : t
                }),
            ]),
            occurredAt: .now
        ))
    }

    func uploadPlacementEvidencePhoto(_ image: UIImage, for toolId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.85) else {
            throw ToolServiceError.addFailed("Could not process image")
        }
        let path = "tool_placements/\(toolId.uuidString)/\(UUID().uuidString).jpg"
        let bucket = supabase.storage.from("photos")
        try await bucket.upload(path, data: imageData, options: FileOptions(
            cacheControl: StorageCacheControl.immutableOneYear,
            contentType: "image/jpeg",
            upsert: false
        ))
        return try bucket.getPublicURL(path: path).absoluteString
    }

    // MARK: - Batch

    func batchCheckOut(_ tools: [Obj], to userId: UUID, notes: String? = nil) async throws -> (tools: [Obj], message: String) {
        guard !tools.isEmpty else { return ([], "No tools to check out") }
        var results: [Obj] = []
        for tool in tools where tool.isAvailable {
            if let checked = try? await checkOut(tool, to: userId, notes: notes) { results.append(checked) }
        }
        let total = try await fetchAssigned(to: userId).count
        return (results, "Checked out \(results.count) tools. You now have \(total) total.")
    }

    func batchCheckIn(_ tools: [Obj], by userId: UUID, notes: String? = nil) async throws -> (tools: [Obj], message: String) {
        guard !tools.isEmpty else { return ([], "No tools to return") }
        var results: [Obj] = []
        for tool in tools { results.append(try await checkIn(tool, by: userId, notes: notes)) }
        let remaining = try await fetchAssigned(to: userId).count
        let msg = remaining > 0 ? "Returned \(tools.count) tools. \(remaining) remaining." : "Returned \(tools.count) tools. All returned!"
        return (results, msg)
    }

    // MARK: - Return

    func returnTools(_ tools: [Obj]) async throws {
        guard let user = await currentUser() else { return }
        for tool in tools { _ = try await checkIn(tool, by: user.id, notes: "Returned via scanner") }
    }

    func returnTool(qrCode: String) async throws -> Obj? {
        guard let tool = try await fetch(byQRCode: qrCode) else { throw ToolServiceError.toolNotFound }
        guard let user = await currentUser(), tool.assignedTo == user.id else {
            throw ToolServiceError.unauthorized("This tool is not assigned to you")
        }
        try await returnTools([tool])
        return tool
    }

    // MARK: - Logs

    func fetchLogs(for userId: UUID) async throws -> [Evt] {
        let excluded = ["inspection", "supply_created", "supply_consume", "supply_restock", "supply_updated", "supply_deleted", "supply_adjust"]
        return try await store.events(actorId: userId, excludingTypes: excluded, limit: 100)
    }

    func fetchLogs(forTool toolId: UUID) async throws -> [Evt] {
        try await store.events(objectId: toolId, limit: 100)
    }

    func log(_ entry: Evt) async throws {
        try await store.insert(entry)
    }

    func logBatch(_ entries: [Evt]) async throws {
        for entry in entries { try? await log(entry) }
    }

    // MARK: - Image

    func uploadToolImage(_ image: UIImage, for toolId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else { throw ToolServiceError.addFailed("Failed to process image") }
        let path = "tools/\(toolId.uuidString)/avatar.jpg"
        let bucket = supabase.storage.from("photos")
        _ = try? await bucket.remove(paths: [path])
        _ = try await bucket.upload(path, data: imageData, options: FileOptions(
            cacheControl: StorageCacheControl.revalidatedHourly,
            contentType: "image/jpeg",
            upsert: false
        ))
        let urlString = try bucket.getPublicURL(path: path).absoluteString
        if var tool = try await fetch(byId: toolId) { tool.imageUrl = urlString; _ = try await update(tool) }
        return urlString
    }

    func loadToolImage(from urlString: String) async -> UIImage? {
        await ImageLoader.loadImage(from: urlString, supabase: supabase)
    }

    func deleteToolImage(for toolId: UUID) async throws {
        _ = try await supabase.storage.from("photos").remove(paths: ["tools/\(toolId.uuidString)/avatar.jpg"])
        if var tool = try await fetch(byId: toolId) { tool.imageUrl = nil; _ = try await update(tool) }
    }

    func generateQRCode(for tool: Obj) -> String { tool.resolvedQRCode }

    // MARK: - Helpers

    func currentUserId() async -> UUID { await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() } }
    func currentUser() async -> User? { await MainActor.run { AuthManager.shared.currentUser } }
    func currentProject() async -> Obj? { nil }

    private func logEvent(objectId: UUID, orgId: UUID, type: String, actorId: UUID, notes: String? = nil, projectId: UUID? = nil) async throws {
        try await store.insert(EventRecord(
            objectId: objectId, orgId: orgId, type: type, actorId: actorId,
            payload: .compact(["notes": .from(notes), "project_id": .from(projectId), "action_raw": .string(type)])
        ))
    }

    // MARK: - Assigned Tools

    @Published var assignedTools: [Obj] = []
    @Published var isLoading = false
    @Published var error: String?

    func refreshAssigned() async {
        guard let user = await currentUser() else { return }
        await MainActor.run { isLoading = true; error = nil }
        do { let tools = try await fetchAssigned(to: user.id); await MainActor.run { assignedTools = tools } }
        catch { await MainActor.run { self.error = error.localizedDescription } }
        await MainActor.run { isLoading = false }
    }

    var totalAssignedValue: Double { assignedTools.compactMap(\.purchasePrice).reduce(0, +) }
    var formattedTotalValue: String { Formatters.currency.string(from: NSNumber(value: totalAssignedValue)) ?? "$0.00" }
    var assignedToolCount: Int { assignedTools.count }
    var hasAssignedTools: Bool { !assignedTools.isEmpty }
}

enum ToolServiceError: LocalizedError {
    case fetchFailed(String), addFailed(String), updateFailed(String), deleteFailed(String)
    case invalidData, toolNotFound, unauthorized(String), alreadyCheckedOut

    var errorDescription: String? {
        switch self {
        case .fetchFailed(let m): return "Failed to fetch tools: \(m)"
        case .addFailed(let m): return "Failed to add tool: \(m)"
        case .updateFailed(let m): return "Failed to update tool: \(m)"
        case .deleteFailed(let m): return "Failed to delete tool: \(m)"
        case .invalidData: return "Invalid tool data"
        case .toolNotFound: return "Tool not found"
        case .unauthorized(let m): return m
        case .alreadyCheckedOut: return "Tool was already checked out by another user"
        }
    }
}
