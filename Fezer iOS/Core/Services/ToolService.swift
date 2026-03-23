import Foundation
import UIKit
import Supabase

// MARK: - Tool Service

class ToolService: ObservableObject {
    static let shared = ToolService()

    private let supabase = SupabaseService.shared.supabaseClient

    static let publicSelectQuery = """
        id, name, qr_code, status, assigned_to, category_id, tag_names, purchase_price, serial_number, project_id, created_at, image_url, bundle_id, company_id, created_by, archived_at, archived_reason,
        projects:project_id (name, location),
        tool_categories:category_id (name),
        tool_bundles:bundle_id (name),
        companies:company_id (name)
    """

    private static let selectQuery = publicSelectQuery

    /// Minimal select (no joins) for updates. Joins can trigger RLS on related tables and block RETURNING for bundle tools.
    private static let minimalSelectQuery = "id, name, qr_code, status, assigned_to, category_id, tag_names, purchase_price, serial_number, project_id, created_at, image_url, bundle_id, company_id, created_by, archived_at, archived_reason"

    private static let logSelectQuery = """
        id, tool_id, user_id, action, notes, location, timestamp, project_id,
        projects:project_id (name)
    """

    private init() {}

    /// Page size for paginated fetches. Kept low for fast initial load.
    static let pageSize = 50

    // MARK: - Fetch

    /// Fetches a page of tools. Use for inventory list with load-more.
    /// - Parameter archivedOnly: If true, returns only archived tools. If false, excludes archived.
    func fetchPage(limit: Int = pageSize, offset: Int = 0, archivedOnly: Bool = false) async throws -> [Tool] {
        let to = offset + limit - 1
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("is_archived", value: archivedOnly)
            .order("created_at", ascending: false)
            .range(from: offset, to: to)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .compactMap { $0.toTool() }
    }

    /// Fetches up to 1000 tools. For pickers, stats, etc. Prefer fetchPage for main inventory.
    /// Excludes archived tools by default.
    func fetchAll(archivedOnly: Bool = false) async throws -> [Tool] {
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("is_archived", value: archivedOnly)
            .order("created_at", ascending: false)
            .range(from: 0, to: 999)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .compactMap { $0.toTool() }
    }

    func fetch(for projectId: UUID) async throws -> [Tool] {
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("project_id", value: projectId.uuidString)
            .eq("is_archived", value: false)
            .order("name", ascending: true)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .compactMap { $0.toTool() }
    }

    func fetch(byId toolId: UUID) async throws -> Tool? {
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("id", value: toolId.uuidString)
            .single()
            .execute()
        return try? JSONDecoder().decode(ToolResponse.self, from: response.data).toTool()
    }

    func fetch(byQRCode qrCode: String) async throws -> Tool? {
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("qr_code", value: qrCode)
            .limit(1)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .first?.toTool()
    }

    func fetchAssigned(to userId: UUID) async throws -> [Tool] {
        let response = try await supabase.schema("api").from("tools")
            .select(Self.selectQuery)
            .eq("assigned_to", value: userId.uuidString)
            .eq("status", value: "checked-out")
            .order("name", ascending: true)
            .execute()
        return try JSONDecoder().decode([ToolResponse].self, from: response.data)
            .compactMap { $0.toTool() }
    }

    // MARK: - Mutate

    /// Creates a copy of the tool with a new id, available status, and no assignment.
    func duplicate(_ source: Tool) async throws -> Tool {
        let copy = Tool(
            id: UUID(),
            name: source.name,
            qrCode: nil,
            status: .available,
            assignedTo: nil,
            category: source.category,
            categoryId: source.categoryId,
            tagNames: source.tagNames,
            purchasePrice: source.purchasePrice,
            serialNumber: source.serialNumber,
            projectId: nil,
            imageUrl: source.imageUrl,
            bundleId: source.bundleId,
            bundleName: source.bundleName,
            companyId: source.companyId,
            companyName: source.companyName,
            createdBy: await currentUserId()
        )
        return try await add(copy, tagIds: nil)
    }

    func add(_ tool: Tool, tagIds: [UUID]? = nil) async throws -> Tool {
        var toolWithCreator = tool
        if toolWithCreator.createdBy == nil {
            toolWithCreator.createdBy = await currentUserId()
        }
        let response = try await supabase.schema("api").from("tools")
            .insert(ToolInsert(from: toolWithCreator))
            .select()
            .single()
            .execute()
        guard let newTool = try JSONDecoder().decode(ToolResponse.self, from: response.data).toTool() else {
            throw ToolServiceError.invalidData
        }
        if let ids = tagIds, !ids.isEmpty {
            try await syncTagAssignments(toolId: newTool.id, tagIds: ids)
        }
        try await log(ToolLog(toolId: newTool.id, userId: currentUserId(), action: .created, notes: "Added to inventory"))
        return newTool
    }

    /// - Parameter tagIdsPerIndex: Optional. tagIdsPerIndex[i] = tag IDs for tools[i]. Applied after insert.
    func addBatch(_ tools: [Tool], tagIdsPerIndex: [[UUID]]? = nil) async throws -> [Tool] {
        guard !tools.isEmpty else { return [] }
        let userId = await currentUserId()
        let toolsWithCreator = tools.map { t -> Tool in
            var copy = t
            if copy.createdBy == nil { copy.createdBy = userId }
            return copy
        }
        let response = try await supabase.schema("api").from("tools")
            .insert(toolsWithCreator.map(ToolInsert.init))
            .select()
            .execute()
        let newTools = try JSONDecoder().decode([ToolResponse].self, from: response.data).compactMap { $0.toTool() }
        if let tagIdsList = tagIdsPerIndex, tagIdsList.count == newTools.count {
            for (i, tool) in newTools.enumerated() where !tagIdsList[i].isEmpty {
                try? await syncTagAssignments(toolId: tool.id, tagIds: tagIdsList[i])
            }
        }
        let logs = newTools.map { ToolLog(toolId: $0.id, userId: userId, action: .created, notes: "Added to inventory (batch)") }
        try await logBatch(logs)
        return newTools
    }

    func update(_ tool: Tool, syncTagIds: [UUID]? = nil) async throws -> Tool {
        let toolUpdate = ToolUpdate(
            name: tool.name, qrCode: tool.qrCode, status: tool.status,
            assignedTo: tool.assignedTo, categoryId: tool.categoryId, tagNames: tool.tagNames.isEmpty ? nil : tool.tagNames,
            purchasePrice: tool.purchasePrice, serialNumber: tool.serialNumber,
            projectId: tool.projectId,
            companyId: tool.companyId,
            encodeProjectIdAsNull: tool.projectId == nil,
            encodeCategoryIdAsNull: tool.categoryId == nil,
            encodeCompanyIdAsNull: tool.companyId == nil
        )
        let response = try await supabase.schema("api").from("tools")
            .update(toolUpdate)
            .eq("id", value: tool.id.uuidString)
            .select(Self.minimalSelectQuery)
            .execute()
        let decoded = try JSONDecoder().decode([ToolResponse].self, from: response.data)
        var updated: Tool?
        if let first = decoded.first(where: { $0.id == tool.id.uuidString }).flatMap({ $0.toTool() })
            ?? decoded.first.flatMap({ $0.toTool() }) {
            updated = first
        } else {
            updated = try await updateFallbackFetch(tool: tool, toolUpdate: toolUpdate)
        }
        guard var result = updated else {
            throw ToolServiceError.invalidData
        }
        result.projectName = result.projectName ?? tool.projectName
        result.projectLocation = result.projectLocation ?? tool.projectLocation
        result.category = result.category ?? tool.category
        result.bundleName = result.bundleName ?? tool.bundleName
        result.companyName = result.companyName ?? tool.companyName
        if let tagIds = syncTagIds {
            try await syncTagAssignments(toolId: tool.id, tagIds: tagIds)
        }
        return result
    }

    /// Fallback when update RETURNING returns 0 rows (e.g. RLS on bundle tools). Performs update without select, then fetches.
    private func updateFallbackFetch(tool: Tool, toolUpdate: ToolUpdate) async throws -> Tool? {
        _ = try await supabase.schema("api").from("tools")
            .update(toolUpdate)
            .eq("id", value: tool.id.uuidString)
            .execute()
        guard let fetched = try await fetch(byId: tool.id) else { return nil }
        if let expectedStatus = toolUpdate.status.flatMap(ItemStatus.init(rawValue:)),
           fetched.status != expectedStatus {
            throw ToolServiceError.invalidData
        }
        return fetched
    }

    func syncTagAssignments(toolId: UUID, tagIds: [UUID]) async throws {
        _ = try await supabase.schema("api").from("tool_tag_assignments")
            .delete()
            .eq("tool_id", value: toolId.uuidString)
            .execute()
        guard !tagIds.isEmpty else { return }
        let rows = tagIds.map { ["tool_id": toolId.uuidString, "tag_id": $0.uuidString] }
        _ = try await supabase.schema("api").from("tool_tag_assignments")
            .insert(rows)
            .execute()
    }

    /// Archives a tool (soft delete). Requires a reason. Tool is excluded from main inventory.
    func archive(_ tool: Tool, reason: ToolArchiveReason) async throws {
        let now = Formatters.iso8601.string(from: Date())
        let update = ToolUpdate(archivedAt: now, archiveReason: reason.rawValue)
        _ = try await supabase.schema("api").from("tools")
            .update(update)
            .eq("id", value: tool.id.uuidString)
            .execute()
        try await log(ToolLog(toolId: tool.id, userId: await currentUserId(), action: .lost, notes: "Archived: \(reason.displayName)"))
    }

    /// Restores an archived tool to the main inventory.
    func unarchive(_ tool: Tool) async throws {
        let update = ToolUpdate(encodeArchivedAsNull: true)
        _ = try await supabase.schema("api").from("tools")
            .update(update)
            .eq("id", value: tool.id.uuidString)
            .execute()
        try await log(ToolLog(toolId: tool.id, userId: await currentUserId(), action: .found, notes: "Restored from archive"))
    }

    /// Permanently deletes a tool. Use only from archive view. Removes logs first.
    func delete(_ tool: Tool) async throws {
        _ = try await supabase.schema("api").from("tool_logs")
            .delete()
            .eq("tool_id", value: tool.id.uuidString)
            .execute()

        _ = try await supabase.schema("api").from("tools")
            .delete()
            .eq("id", value: tool.id.uuidString)
            .execute()
    }

    // MARK: - Checkout / Checkin

    func checkOut(_ tool: Tool, to userId: UUID, notes: String? = nil) async throws -> Tool {
        guard tool.status == .available else { throw ToolServiceError.alreadyCheckedOut }
        let project = await currentProject()
        let updatePayload = ToolUpdate(status: .checkedOut, assignedTo: userId)
        do {
            let response = try await supabase.schema("api").from("tools")
                .update(updatePayload)
                .eq("id", value: tool.id.uuidString)
                .eq("status", value: "available")
                .select()
                .single()
                .execute()
            guard let result = try JSONDecoder().decode(ToolResponse.self, from: response.data).toTool() else {
                throw ToolServiceError.invalidData
            }
            try await log(ToolLog(
                toolId: tool.id, userId: userId, action: .checkOut,
                notes: notes, projectId: project?.id, projectName: project?.name
            ))
            return result
        } catch {
            let ns = error as NSError
            if ns.localizedDescription.contains("0 rows") || ns.localizedDescription.lowercased().contains("no rows") || ns.localizedDescription.contains("PGRST116") {
                throw ToolServiceError.alreadyCheckedOut
            }
            throw error
        }
    }

    func checkIn(_ tool: Tool, by userId: UUID, notes: String? = nil) async throws -> Tool {
        let project = await currentProject()
        var updated = tool
        updated.status = .available
        updated.assignedTo = nil
        let result = try await update(updated)
        try await log(ToolLog(
            toolId: tool.id, userId: userId, action: .checkIn,
            notes: notes, projectId: project?.id, projectName: project?.name
        ))
        return result
    }

    func transfer(_ tool: Tool, from: UUID, to: UUID, notes: String? = nil) async throws -> Tool {
        var updated = tool
        updated.assignedTo = to
        let result = try await update(updated)
        try await log(ToolLog(toolId: tool.id, userId: to, action: .transfer, notes: notes ?? "Transferred"))
        return result
    }

    // MARK: - Batch Checkout / Checkin

    func batchCheckOut(_ tools: [Tool], to userId: UUID, notes: String? = nil) async throws -> (tools: [Tool], message: String) {
        guard !tools.isEmpty else { return ([], "No tools to check out") }
        let project = await currentProject()
        var results: [Tool] = []

        for tool in tools {
            guard tool.status == .available else { continue }
            let update = ToolUpdate(status: .checkedOut, assignedTo: userId)
            let response = try await supabase.schema("api").from("tools")
                .update(update)
                .eq("id", value: tool.id.uuidString)
                .eq("status", value: "available")
                .select()
                .execute()
            let decoded = try JSONDecoder().decode([ToolResponse].self, from: response.data)
            if let updated = decoded.first?.toTool() {
                results.append(updated)
            }
        }

        let logs = results.map {
            ToolLog(toolId: $0.id, userId: userId, action: .checkOut, notes: notes, projectId: project?.id, projectName: project?.name)
        }
        try await logBatch(logs)

        let total = try await fetchAssigned(to: userId).count
        return (results, "Checked out \(results.count) tools. You now have \(total) total.")
    }

    func batchCheckIn(_ tools: [Tool], by userId: UUID, notes: String? = nil) async throws -> (tools: [Tool], message: String) {
        guard !tools.isEmpty else { return ([], "No tools to return") }

        let project = await currentProject()
        var results: [Tool] = []

        for tool in tools {
            let update = ToolUpdate(status: .available)
            _ = try await supabase.schema("api").from("tools").update(update).eq("id", value: tool.id.uuidString).execute()
            var t = tool; t.status = .available; t.assignedTo = nil
            results.append(t)
        }

        let logs = tools.map {
            ToolLog(toolId: $0.id, userId: userId, action: .checkIn, notes: notes, projectId: project?.id, projectName: project?.name)
        }
        try await logBatch(logs)

        let remaining = try await fetchAssigned(to: userId).count
        let msg = remaining > 0
            ? "Returned \(tools.count) tools. \(remaining) remaining."
            : "Returned \(tools.count) tools. All returned!"
        return (results, msg)
    }

    // MARK: - Return Operations (used by clock-out flow)

    func returnTools(_ tools: [Tool]) async throws {
        guard let user = await currentUser() else { return }
        for tool in tools {
            var t = tool
            t.status = .available
            t.assignedTo = nil
            _ = try await update(t)
            try await log(ToolLog(toolId: tool.id, userId: user.id, action: .checkIn, notes: "Returned via scanner"))
        }
    }

    func returnTool(qrCode: String) async throws -> Tool? {
        guard let tool = try await fetch(byQRCode: qrCode) else { throw ToolServiceError.toolNotFound }
        guard let user = await currentUser(), tool.assignedTo == user.id else {
            throw ToolServiceError.unauthorized("This tool is not assigned to you")
        }
        try await returnTools([tool])
        return tool
    }

    // MARK: - Logs

    func fetchLogs(for userId: UUID) async throws -> [ToolLog] {
        let response = try await supabase.schema("api").from("tool_logs")
            .select(Self.logSelectQuery)
            .eq("user_id", value: userId.uuidString)
            .order("timestamp", ascending: false)
            .limit(100)
            .execute()
        return try JSONDecoder().decode([ToolLogResponse].self, from: response.data)
            .compactMap { $0.toToolLog() }
    }

    func fetchLogs(forTool toolId: UUID) async throws -> [ToolLog] {
        let response = try await supabase.schema("api").from("tool_logs")
            .select(Self.logSelectQuery)
            .eq("tool_id", value: toolId.uuidString)
            .order("timestamp", ascending: false)
            .limit(100)
            .execute()
        return try JSONDecoder().decode([ToolLogResponse].self, from: response.data)
            .compactMap { $0.toToolLog() }
    }

    func log(_ entry: ToolLog) async throws {
        _ = try await supabase.schema("api").from("tool_logs").insert(ToolLogInsert(from: entry)).execute()
    }

    func logBatch(_ entries: [ToolLog]) async throws {
        guard !entries.isEmpty else { return }
        _ = try await supabase.schema("api").from("tool_logs").insert(entries.map(ToolLogInsert.init)).execute()
    }

    // MARK: - Tool Image

    func uploadToolImage(_ image: UIImage, for toolId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw ToolServiceError.addFailed("Failed to process image")
        }
        let path = "tools/\(toolId.uuidString)/avatar.jpg"
        let bucket = supabase.storage.from("photos")

        // Remove existing file first, then upload fresh (avoids needing UPDATE storage policy)
        _ = try? await bucket.remove(paths: [path])
        _ = try await bucket.upload(path, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: false))

        let publicURL = try bucket.getPublicURL(path: path)
        let urlString = publicURL.absoluteString
        let update = ToolUpdate(imageUrl: urlString)
        _ = try await supabase.schema("api").from("tools")
            .update(update)
            .eq("id", value: toolId.uuidString)
            .execute()
        return urlString
    }

    /// Load a tool image from a stored URL string.
    ///
    /// Why this exists: many buckets are private (or use policies) so plain URL fetches
    /// fail. When the URL looks like a Supabase Storage object URL, we download through
    /// the Storage SDK (authenticated) first, then fall back to direct URL download.
    func loadToolImage(from urlString: String) async -> UIImage? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed) else { return nil }

        if let (bucket, path) = Self.parseSupabaseStoragePath(from: url) {
            do {
                let data = try await supabase.storage
                    .from(bucket)
                    .download(path: path)
                if let image = UIImage(data: data) { return image }
            } catch {
                // Fall back to direct URL below.
            }
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) { return nil }
            return UIImage(data: data)
        } catch {
            return nil
        }
    }

    func deleteToolImage(for toolId: UUID) async throws {
        let path = "tools/\(toolId.uuidString)/avatar.jpg"
        _ = try await supabase.storage
            .from("photos")
            .remove(paths: [path])
        let update = ToolUpdate(encodeImageUrlAsNull: true)
        _ = try await supabase.schema("api").from("tools")
            .update(update)
            .eq("id", value: toolId.uuidString)
            .execute()
    }

    private static func parseSupabaseStoragePath(from url: URL) -> (bucket: String, path: String)? {
        // Expected formats:
        // - /storage/v1/object/public/<bucket>/<path...>
        // - /storage/v1/object/authenticated/<bucket>/<path...>
        let parts = url.pathComponents.filter { $0 != "/" }
        guard let objectIdx = parts.firstIndex(of: "object") else { return nil }
        var idx = objectIdx + 1
        if idx < parts.count, parts[idx] == "public" || parts[idx] == "authenticated" {
            idx += 1
        }
        guard idx < parts.count else { return nil }
        let bucket = parts[idx]
        let pathParts = parts.suffix(from: idx + 1)
        guard !bucket.isEmpty, !pathParts.isEmpty else { return nil }
        return (bucket, pathParts.joined(separator: "/"))
    }

    // MARK: - QR Code

    func generateQRCode(for tool: Tool) -> String {
        tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
    }

    // MARK: - Helpers

    private func currentUserId() async -> UUID {
        await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() }
    }

    private func currentUser() async -> User? {
        await MainActor.run { AuthManager.shared.currentUser }
    }

    private func currentProject() async -> Project? {
        await MainActor.run { ClockInOutManager.shared.currentProject }
    }

    // MARK: - Assigned tools convenience (replaces UserToolsService)

    @Published var assignedTools: [Tool] = []
    @Published var isLoading = false
    @Published var error: String?

    func refreshAssigned() async {
        guard let user = await currentUser() else { return }
        await MainActor.run { isLoading = true; error = nil }
        do {
            let tools = try await fetchAssigned(to: user.id)
            await MainActor.run { assignedTools = tools }
        } catch {
            await MainActor.run { self.error = error.localizedDescription }
        }
        await MainActor.run { isLoading = false }
    }

    var totalAssignedValue: Double { assignedTools.compactMap(\.purchasePrice).reduce(0, +) }
    var formattedTotalValue: String { Formatters.currency.string(from: NSNumber(value: totalAssignedValue)) ?? "$0.00" }
    var assignedToolCount: Int { assignedTools.count }
    var hasAssignedTools: Bool { !assignedTools.isEmpty }
}

// Backward compatibility
typealias ToolTrackingService = ToolService
typealias UserToolsService = ToolService

// MARK: - Errors

enum ToolServiceError: LocalizedError {
    case fetchFailed(String)
    case addFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case invalidData
    case toolNotFound
    case unauthorized(String)
    case alreadyCheckedOut

    var errorDescription: String? {
        switch self {
        case .fetchFailed(let msg): return "Failed to fetch tools: \(msg)"
        case .addFailed(let msg): return "Failed to add tool: \(msg)"
        case .updateFailed(let msg): return "Failed to update tool: \(msg)"
        case .deleteFailed(let msg): return "Failed to delete tool: \(msg)"
        case .invalidData: return "Invalid tool data"
        case .toolNotFound: return "Tool not found"
        case .unauthorized(let msg): return msg
        case .alreadyCheckedOut: return "Tool was already checked out by another user"
        }
    }
}

// Keep old error type name
typealias ToolTrackingError = ToolServiceError
