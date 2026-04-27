import Foundation
import SwiftUI
import Combine
import Supabase

// MARK: - Task ↔ inventory row (V2)

struct TaskInventoryAllocationRow: Identifiable {
    let object: Obj
    let edgeId: UUID
    var lastLocation: Loc?
    var id: UUID { object.id }
}

// MARK: - Home Access: Task Detail ViewModel
/// ViewModel for TaskDetailSheet - Contains only task detail business logic

struct PendingParticipationRequestRow: Identifiable {
    let notificationId: UUID
    let requesterId: UUID
    var requesterDisplayName: String
    var id: UUID { notificationId }
}

@MainActor
class TaskDetailViewModel: ObservableObject {

    // MARK: - Dependencies
    private let store = Store.shared
    private let authManager = AuthManager.shared

    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var taskUpdates: [Evt] = []
    @Published var checklistItems: [Obj] = []
    @Published var checklistItemAttachments: [UUID: [Obj]] = [:]
    @Published var taskAttachments: [Obj] = []
    @Published var isLoadingAttachments: Bool = false
    @Published var childTasks: [Obj] = []
    @Published var isLoadingChildTasks: Bool = false
    @Published var progressPercent: Int = 0
    @Published var collaborators: [Edge] = []
    /// Bumps when collaborator edges are reloaded so embedded participant UIs can refresh.
    @Published private(set) var participantsRefreshTick: Int = 0
    /// Open join requests for the task creator (from `api.notifications`).
    @Published var pendingParticipationRequests: [PendingParticipationRequestRow] = []
    @Published var participationRequestSubmitFailedMessage: String?
    @Published var isSendingParticipationRequest = false
    @Published var isResolvingParticipationRequest = false
    @Published var didSendParticipationRequest = false
    @Published var isDelegating: Bool = false
    @Published var delegateSuccessMessage: String? = nil

    // Work session tracking
    @Published var activeSessionStart: Date?
    @Published var activeSessionNumber: Int = 0
    @Published var requirePhotoOnEnd: Bool = false
    @Published var requireCommentOnEnd: Bool = false

    // MARK: - New Social Media Properties
    @Published var newCommentText = ""
    @Published var isSubmittingComment = false
    @Published var newChecklistText = ""

    // MARK: - Attachments
    struct NewAttachment: Identifiable {
        let id: UUID
        let data: Data
        let fileName: String
        let fileType: String // MIME type
        init(data: Data, fileName: String, fileType: String) {
            self.id = UUID()
            self.data = data
            self.fileName = fileName
            self.fileType = fileType
        }
    }
    @Published var attachments: [NewAttachment] = []

    /// Staged files for the next send (orb task thread + task chat). Enforced in `addAttachment` and when posting comments.
    static let maxAttachmentsPerMessage = 10

    /// Live height of `TaskThreadComposerBar` (home orb task chat) so embedded chat scroll bottom inset clears the floating composer.
    @Published var taskThreadComposerBarMeasuredHeight: CGFloat = 56

    // MARK: - Upload UI State
    @Published var isUploadingAttachment: Bool = false
    @Published var isUploadingChecklistItemAttachment: Bool = false
    @Published var uploadSuccessMessage: String? = nil
    private var progressSaveTask: _Concurrency.Task<Void, Never>?

    // User cache for performance (now stores User)
    private var userCache: [UUID: User] = [:]

    // Cache resolved preview URLs to avoid regenerating signed links repeatedly
    private var previewURLCache: [String: URL] = [:] // key: attachment.filePath
    private var thumbnailPrefetchTask: _Concurrency.Task<Void, Never>?
    private var loadTaskDataTask: _Concurrency.Task<Void, Never>?
    private let attachmentExistenceCheckBatchSize = 4
    /// Debounced saves for per-collaborator permission rows (key = relationship edge id)
    private var pendingCollaboratorPermissionTasks: [UUID: _Concurrency.Task<Void, Never>] = [:]
    private var pendingCollaboratorPermissionValues: [UUID: CollaboratorPermissionState] = [:]

    private struct CollaboratorPermissionState {
        let canEdit: Bool
        let canComplete: Bool
        let canLeave: Bool
        let canInvite: Bool
    }

    // MARK: - Pins (client-side persistence for now)
    private let pinnedStore = PinnedMessagesStore()
    @Published var pinnedMessageIds: Set<UUID> = []

    // MARK: - Parent Task (breadcrumb)
    @Published var parentTask: Obj?

    // MARK: - Task ↔ tools & supplies (V2)
    @Published var taskInventoryRows: [TaskInventoryAllocationRow] = []
    @Published var isLoadingTaskInventory = false

    // MARK: - Org id (V2: companyId on TaskDetailed maps to org)
    private func orgId(for task: TaskDetailed) async throws -> UUID {
        if let c = task.companyId { return c }
        return try await store.ensurePersonalOrgId()
    }

    private func uploadToTaskAttachmentsBucket(
        taskId: UUID,
        data: Data,
        fileName: String,
        fileType: String
    ) async throws -> String {
        let path = "\(taskId.uuidString)/\(UUID().uuidString)-\(fileName)"
        try await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .upload(path, data: data, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                contentType: fileType,
                upsert: true
            ))
        return path
    }

    private func uploadAndAddTaskAttachment(
        taskId: UUID,
        orgId: UUID,
        data: Data,
        fileName: String,
        fileType: String,
        by actorId: UUID
    ) async throws -> Obj {
        let path = try await uploadToTaskAttachmentsBucket(taskId: taskId, data: data, fileName: fileName, fileType: fileType)
        return try await store.addTaskAttachment(
            taskId: taskId,
            name: fileName,
            filePath: path,
            fileName: fileName,
            fileType: fileType,
            fileSize: data.count,
            orgId: orgId,
            by: actorId
        )
    }

    // MARK: - Task Detail Data Loading
    func loadTaskData(for task: TaskDetailed) async {
        loadTaskDataTask?.cancel()
        let taskRunner = _Concurrency.Task<Void, Never> { [weak self] in
            guard let self else { return }
            await self.performLoadTaskData(for: task)
        }
        loadTaskDataTask = taskRunner
        await taskRunner.value
        if loadTaskDataTask == taskRunner {
            loadTaskDataTask = nil
        }
    }

    private func performLoadTaskData(for task: TaskDetailed) async {
        isLoading = true
        errorMessage = nil
        participationRequestSubmitFailedMessage = nil
        didSendParticipationRequest = false

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadTaskUpdates(for: task) }
            group.addTask { await self.loadChecklistItems(for: task) }
            group.addTask { await self.loadTaskAttachments(for: task) }
            group.addTask { await self.loadCollaborators(for: task) }
            group.addTask { await self.loadChildTasks(for: task) }
            group.addTask { await self.loadParentTask(for: task) }
            group.addTask { await self.loadTaskInventory(for: task) }
        }

        pinnedMessageIds = pinnedStore.loadPins(for: task.id)
        loadSessionState(for: task.id)
        loadEndRequirements(for: task.id)
        if canManageTask(task) {
            await loadParticipationRequests(for: task)
        } else {
            pendingParticipationRequests = []
        }
        isLoading = false
    }

    private func loadParentTask(for task: TaskDetailed) async {
        guard let parentId = task.parentTaskId else {
            parentTask = nil
            return
        }
        do {
            parentTask = try await store.object(id: parentId)
        } catch {
            parentTask = nil
        }
    }

    func loadTaskInventory(for task: TaskDetailed) async {
        isLoadingTaskInventory = true
        defer { isLoadingTaskInventory = false }
        do {
            let objects = try await store.taskInventoryAllocations(taskId: task.id)
            let edges = try await store.taskInventoryAllocationEdges(taskId: task.id)
            var rows: [TaskInventoryAllocationRow] = []
            for obj in objects {
                guard let edge = edges.first(where: { $0.subjectId == obj.id }) else { continue }
                let loc = try? await store.currentLocation(objectId: obj.id)
                rows.append(TaskInventoryAllocationRow(object: obj, edgeId: edge.id, lastLocation: loc))
            }
            rows.sort { $0.object.name.localizedCaseInsensitiveCompare($1.object.name) == .orderedAscending }
            taskInventoryRows = rows
        } catch {
            handleError(error, context: "loading task inventory")
            taskInventoryRows = []
        }
    }

    func addTaskInventoryObject(_ obj: Obj, to task: TaskDetailed) async {
        await addTaskInventoryObjects([obj], to: task)
    }

    func addTaskInventoryObjects(_ objs: [Obj], to task: TaskDetailed) async {
        guard let currentUser = authManager.currentUser else { return }
        guard !objs.isEmpty else { return }
        do {
            for o in objs {
                _ = try await store.addTaskInventoryAllocation(objectId: o.id, taskId: task.id, by: currentUser.id)
            }
            await loadTaskInventory(for: task)
        } catch {
            handleError(error, context: "linking inventory to task")
        }
    }

    func removeTaskInventoryAllocation(_ row: TaskInventoryAllocationRow, task: TaskDetailed) async {
        do {
            try await store.removeTaskInventoryAllocation(edgeId: row.edgeId)
            taskInventoryRows.removeAll { $0.edgeId == row.edgeId }
        } catch {
            handleError(error, context: "removing inventory link")
            await loadTaskInventory(for: task)
        }
    }

    func loadTaskUpdates(for task: TaskDetailed) async {
        do {
            let updates = try await store.events(objectId: task.id, limit: 500)
            for uid in Set(updates.compactMap(\.actorId)) {
                _ = await fetchUserIfNeeded(userId: uid)
            }
            taskUpdates = updates.sorted { $0.occurredAt < $1.occurredAt }
            if let columnProgress = task.progress {
                progressPercent = max(0, min(100, Int(columnProgress)))
            } else if let lastProgress = updates.first(where: { $0.updateDisplay == .progress }),
                      let value = lastProgress.newValue,
                      let percent = Int(value) {
                progressPercent = max(0, min(100, percent))
            } else {
                progressPercent = 0
            }
        } catch {
            debugLog("❌ TaskDetailViewModel: Error loading task updates: \(error)")
            handleError(error, context: "loading task updates")
        }
    }

    private func loadChecklistItems(for task: TaskDetailed) async {
        do {
            var items = try await store.checklists(taskId: task.id)
            items.sort { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) }
            checklistItems = items
            await loadChecklistItemAttachments(for: items)
        } catch {
            debugLog("❌ TaskDetailViewModel: Error loading checklist items: \(error)")
            handleError(error, context: "loading checklist items")
        }
    }

    func loadChecklistItemAttachments(for items: [Obj]) async {
        var result: [UUID: [Obj]] = [:]
        await withTaskGroup(of: (UUID, [Obj]).self) { group in
            for item in items {
                group.addTask {
                    do {
                        let atts = try await self.store.taskAttachments(taskId: item.id)
                        return (item.id, atts)
                    } catch {
                        return (item.id, [])
                    }
                }
            }
            for await (id, atts) in group {
                result[id] = atts
            }
        }
        checklistItemAttachments = result
    }

    // MARK: - Child Tasks
    private func loadChildTasks(for task: TaskDetailed) async {
        isLoadingChildTasks = true
        defer { isLoadingChildTasks = false }
        do {
            let children = try await store.childTasks(parentId: task.id)
            childTasks = children
            await loadChildTaskCounts()
        } catch {
            handleError(error, context: "loading sub-tasks")
        }
    }

    func reloadChildTasks(for task: TaskDetailed) async {
        await loadChildTasks(for: task)
    }

    var childTaskProgress: (completed: Int, total: Int) {
        let completed = childTasks.filter { $0.taskStatus == .completed }.count
        return (completed, childTasks.count)
    }

    // MARK: - Infinite Nesting: Create Child Task
    @Published var childTaskCounts: [UUID: Int] = [:]

    func createChildTask(title: String, for parent: TaskDetailed) async -> Obj? {
        guard let currentUser = authManager.currentUser else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let orgId = try await orgId(for: parent)
            let created = try await store.createTask(
                title: trimmed,
                orgId: orgId,
                description: nil,
                priority: parent.priority,
                status: .upcoming,
                assignedTo: nil,
                projectId: parent.projectId,
                categoryId: parent.categoryId,
                parentTaskId: parent.id,
                locationId: parent.locationId,
                estimatedHours: nil,
                createdBy: currentUser.id
            )
            await reloadChildTasks(for: parent)
            return created
        } catch {
            handleError(error, context: "creating sub-task")
            return nil
        }
    }

    func loadChildTaskCounts() async {
        let tasks = childTasks
        var counts: [UUID: Int] = [:]
        await withTaskGroup(of: (UUID, Int).self) { group in
            for child in tasks {
                group.addTask { [store] in
                    let n = (try? await store.childTasks(parentId: child.id, includeCompleted: true).count) ?? 0
                    return (child.id, n)
                }
            }
            for await (id, count) in group {
                counts[id] = count
            }
        }
        childTaskCounts = counts
    }

    func renameChildTask(_ child: Obj, newTitle: String, parent: TaskDetailed) async {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != child.name else { return }
        do {
            guard var updated = try await store.object(id: child.id) else { return }
            updated.name = trimmed
            try await store.update(updated)
            await reloadChildTasks(for: parent)
        } catch {
            handleError(error, context: "renaming sub-task")
        }
    }

    // MARK: - Checklist Actions
    func addChecklistItem(to task: TaskDetailed) async {
        let text = newChecklistText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let currentUser = authManager.currentUser else { return }
        do {
            let orgId = try await orgId(for: task)
            let created = try await store.addChecklistItem(
                taskId: task.id,
                text: text,
                orgId: orgId,
                sortOrder: checklistItems.count,
                by: currentUser.id
            )
            checklistItems.append(created)
            newChecklistText = ""
            await syncChecklistProgress(taskId: task.id)
        } catch {
            handleError(error, context: "adding checklist item")
        }
    }

    func toggleChecklistCompletion(_ item: Obj, parentTaskId: UUID) async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            try await store.toggleChecklistItem(item.id, by: currentUser.id)
            if let idx = checklistItems.firstIndex(where: { $0.id == item.id }),
               let refreshed = try await store.object(id: item.id) {
                checklistItems[idx] = refreshed
            }
            await syncChecklistProgress(taskId: parentTaskId)
        } catch {
            handleError(error, context: "toggling checklist item")
        }
    }

    func updateChecklistItem(_ item: Obj, itemText: String) async {
        let text = itemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        do {
            try await store.updateChecklistItemText(item.id, text: text)
            if let idx = checklistItems.firstIndex(where: { $0.id == item.id }),
               let refreshed = try await store.object(id: item.id) {
                checklistItems[idx] = refreshed
            }
        } catch {
            handleError(error, context: "updating checklist item")
        }
    }

    func updateChecklistItemComment(_ item: Obj, comment: String?) async {
        let trimmed = comment?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = (trimmed?.isEmpty == true) ? nil : trimmed
        do {
            guard var o = try await store.object(id: item.id) else { return }
            o.notes = value
            try await store.update(o)
            if let idx = checklistItems.firstIndex(where: { $0.id == o.id }) {
                checklistItems[idx] = o
            }
        } catch {
            handleError(error, context: "updating checklist item comment")
        }
    }

    func uploadChecklistItemAttachment(item: Obj, data: Data, fileName: String, fileType: String) async {
        guard let currentUser = authManager.currentUser else { return }
        isUploadingChecklistItemAttachment = true
        defer { isUploadingChecklistItemAttachment = false }
        do {
            let created = try await uploadAndAddTaskAttachment(
                taskId: item.id,
                orgId: item.orgId,
                data: data,
                fileName: fileName,
                fileType: fileType,
                by: currentUser.id
            )
            checklistItemAttachments[item.id, default: []].append(created)
            uploadSuccessMessage = "Attached \(created.fileName ?? fileName)"
        } catch {
            handleError(error, context: "attaching file to checklist item")
        }
    }

    func deleteChecklistItemAttachment(_ attachment: Obj) async {
        do {
            try await store.deleteTaskAttachment(attachment.id)
            let parentKey = checklistItemAttachments.keys.first { key in
                checklistItemAttachments[key]?.contains(where: { $0.id == attachment.id }) == true
            }
            if let parentKey {
                checklistItemAttachments[parentKey]?.removeAll { $0.id == attachment.id }
            }
        } catch {
            handleError(error, context: "removing attachment")
        }
    }

    func getChecklistItemAttachmentURL(_ attachment: Obj) -> URL? {
        guard let path = attachment.filePath else { return nil }
        do {
            return try SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .getPublicURL(path: path)
        } catch { return nil }
    }

    func getSignedChecklistItemAttachmentURL(_ attachment: Obj, expiresIn: Int = 3600) async -> URL? {
        guard let path = attachment.filePath else { return nil }
        do {
            return try await SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .createSignedURL(path: path, expiresIn: expiresIn)
        } catch { return nil }
    }

    func deleteChecklistItem(_ item: Obj, parentTaskId: UUID) async {
        do {
            try await store.deleteChecklistItem(item.id)
            checklistItems.removeAll { $0.id == item.id }
            checklistItemAttachments.removeValue(forKey: item.id)
            await syncChecklistProgress(taskId: parentTaskId)
        } catch {
            handleError(error, context: "deleting checklist item")
        }
    }

    func assignChecklistItem(_ item: Obj, to userId: UUID?) async {
        do {
            try await store.assignChecklistItem(item.id, to: userId)
            if let idx = checklistItems.firstIndex(where: { $0.id == item.id }),
               let refreshed = try await store.object(id: item.id) {
                checklistItems[idx] = refreshed
            }
        } catch {
            handleError(error, context: "assigning checklist item")
        }
    }

    // MARK: - Bulk Checklist Operations

    func bulkDeleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty else { return }
        do {
            for id in ids {
                try await store.deleteChecklistItem(id)
            }
            checklistItems.removeAll { ids.contains($0.id) }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "deleting checklist items")
        }
    }

    func bulkCompleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty, let currentUser = authManager.currentUser else { return }
        do {
            for id in ids {
                guard let item = checklistItems.first(where: { $0.id == id }), !item.isCompleted else { continue }
                try await store.toggleChecklistItem(id, by: currentUser.id)
            }
            for i in checklistItems.indices where ids.contains(checklistItems[i].id) {
                if let refreshed = try await store.object(id: checklistItems[i].id) {
                    checklistItems[i] = refreshed
                }
            }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "completing checklist items")
        }
    }

    func bulkUncompleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty, let currentUser = authManager.currentUser else { return }
        do {
            for id in ids {
                guard let item = checklistItems.first(where: { $0.id == id }), item.isCompleted else { continue }
                try await store.toggleChecklistItem(id, by: currentUser.id)
            }
            for i in checklistItems.indices where ids.contains(checklistItems[i].id) {
                if let refreshed = try await store.object(id: checklistItems[i].id) {
                    checklistItems[i] = refreshed
                }
            }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "uncompleting checklist items")
        }
    }

    // MARK: - Bulk Import Checklist
    func importChecklistItems(lines: [String], to task: TaskDetailed) async {
        guard let currentUser = authManager.currentUser else { return }
        let startIndex = checklistItems.count
        let orgId = (try? await orgId(for: task)) ?? task.companyId
        guard let orgId else { return }
        do {
            for (offset, line) in lines.enumerated() {
                let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                let created = try await store.addChecklistItem(
                    taskId: task.id,
                    text: t,
                    orgId: orgId,
                    sortOrder: startIndex + offset,
                    by: currentUser.id
                )
                checklistItems.append(created)
            }
        } catch {
            handleError(error, context: "importing checklist items")
        }
        await syncChecklistProgress(taskId: task.id)
    }

    /// Imports pre-built checklist items from the location picker.
    /// Sort orders are rebased to append after existing items.
    func importLocationChecklistItems(_ items: [TaskChecklistItem], to task: TaskDetailed) async {
        guard let currentUser = authManager.currentUser else { return }
        let startIndex = checklistItems.count
        let orgId = (try? await orgId(for: task)) ?? task.companyId
        guard let orgId else { return }
        do {
            for (offset, item) in items.enumerated() {
                let created = try await store.addChecklistItem(
                    taskId: task.id,
                    text: item.itemText,
                    orgId: orgId,
                    sortOrder: startIndex + offset,
                    by: currentUser.id
                )
                checklistItems.append(created)
            }
        } catch {
            handleError(error, context: "importing location checklist items")
        }
        await syncChecklistProgress(taskId: task.id)
    }

    // MARK: - Checklist → Progress Sync
    func syncChecklistProgress(taskId: UUID) async {
        let total = checklistItems.count
        guard total > 0 else { return }
        let completed = checklistItems.filter(\.isCompleted).count
        let percent = Int((Double(completed) / Double(total) * 100).rounded())
        guard percent != progressPercent else { return }
        progressPercent = percent
        do {
            try await store.setTaskProgress(taskId, percent: Double(percent), estimatedHours: nil, actualHours: nil)
        } catch {
            // silent – progress is a convenience sync
        }
    }

    private func loadTaskAttachments(for task: TaskDetailed) async {
        await MainActor.run { isLoadingAttachments = true }
        defer { _Concurrency.Task { await MainActor.run { isLoadingAttachments = false } } }
        do {
            let attachments = try await store.taskAttachments(taskId: task.id)
            let sorted = attachments.sorted { $0.createdAt > $1.createdAt }
            await MainActor.run { self.taskAttachments = sorted }
        } catch is CancellationError {
            return
        } catch {
            debugLog("❌ TaskDetailViewModel: Error loading task attachments: \(error)")
            handleError(error, context: "loading task attachments")
        }
    }

    /// Remove attachments that no longer exist in storage and best-effort delete their DB rows
    private func reconcileOrphanedAttachments(for task: TaskDetailed) async {
        let current = taskAttachments
        if current.isEmpty { return }
        var missing: [Obj] = []

        var startIndex = 0
        while startIndex < current.count {
            let endIndex = min(startIndex + attachmentExistenceCheckBatchSize, current.count)
            let batch = Array(current[startIndex..<endIndex])
            await withTaskGroup(of: (Obj, Bool).self) { group in
                for att in batch {
                    group.addTask { [weak self] in
                        guard let self = self else { return (att, true) }
                        let url = await self.getBestAttachmentURLForPreview(att)
                        guard let url = url else { return (att, false) }
                        var request = URLRequest(url: url)
                        request.httpMethod = "HEAD"
                        request.cachePolicy = .reloadIgnoringLocalCacheData
                        request.timeoutInterval = 6
                        do {
                            let (_, response) = try await URLSession.shared.data(for: request)
                            if let http = response as? HTTPURLResponse {
                                return (att, (200...399).contains(http.statusCode))
                            }
                            return (att, true)
                        } catch {
                            return (att, false)
                        }
                    }
                }
                for await (att, exists) in group {
                    if !exists { missing.append(att) }
                }
            }
            startIndex = endIndex
        }

        if missing.isEmpty { return }

        await MainActor.run {
            let ids = Set(missing.map { $0.id })
            self.taskAttachments.removeAll { ids.contains($0.id) }
        }
        for att in missing {
            if let fp = att.filePath {
                previewURLCache[fp] = nil
                AttachmentPreviewCache.shared.remove(forFilePath: fp)
            }
        }

        _Concurrency.Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            for att in missing {
                do { try await self.store.deleteTaskAttachment(att.id) } catch { }
            }
        }
    }

    // MARK: - Collaborators / Delegation
    func loadCollaborators(for task: TaskDetailed) async {
        do {
            let collabs = try await store.taskCollaborators(taskId: task.id)
            await MainActor.run {
                self.collaborators = collabs
                self.participantsRefreshTick &+= 1
            }
            await withTaskGroup(of: Void.self) { group in
                for c in collabs { group.addTask { _ = await self.fetchUserIfNeeded(userId: c.subjectId) } }
            }
        } catch {
            handleError(error, context: "loading collaborators")
        }
    }

    func delegateTask(_ task: TaskDetailed, to userId: UUID, note: String?) async {
        guard let currentUser = authManager.currentUser else { return }
        isDelegating = true
        defer { isDelegating = false }
        do {
            try await store.assignTask(task.id, to: userId, by: currentUser.id)
            let assigneeName = self.getUserName(userId)
            let prefix = "Delegated to \(assigneeName)."
            let body: String = {
                if let n = note?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty {
                    return prefix + " Note: " + n
                }
                return prefix
            }()
            let created = try await store.addTaskComment(taskId: task.id, text: body, by: currentUser.id, photoUrl: nil)
            await MainActor.run {
                self.taskUpdates.append(created)
                self.delegateSuccessMessage = "Delegated to \(self.getUserName(userId))"
            }
        } catch {
            handleError(error, context: "delegating task")
        }
    }

    private func prefetchAttachmentPreviewURLs(limit: Int) async {
        let slice = Array(taskAttachments.prefix(limit))
        await withTaskGroup(of: Void.self) { group in
            for attachment in slice {
                group.addTask { _ = await self.getBestAttachmentURLForPreview(attachment) }
            }
        }
        thumbnailPrefetchTask?.cancel()
        let items = slice
        thumbnailPrefetchTask = _Concurrency.Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            for att in items where await self.isImageType(att.fileType ?? "") {
                if let thumbURL = await self.getThumbnailURL(for: att, targetSize: CGSize(width: 160, height: 160)) {
                    _ = await AttachmentPreviewCache.shared.thumbnail(for: att, previewURL: thumbURL, targetSize: CGSize(width: 160, height: 160))
                } else if let fallback = await self.getBestAttachmentURLForPreview(att) {
                    _ = await AttachmentPreviewCache.shared.thumbnail(for: att, previewURL: fallback, targetSize: CGSize(width: 160, height: 160))
                }
                if _Concurrency.Task.isCancelled { break }
            }
        }
    }

    // Public helper to load only attachments (for UI testing without other API calls)
    func loadAttachmentsOnly(for task: TaskDetailed) async {
        await loadTaskAttachments(for: task)
    }

    // MARK: - Task Actions
    func deleteTask(_ task: TaskDetailed) async {
        do {
            try await store.deleteTask(task.id)
            debugLog("✅ TaskDetailViewModel: Task deleted successfully")
        } catch {
            debugLog("❌ TaskDetailViewModel: Error deleting task: \(error)")
            handleError(error, context: "deleting task")
        }
    }

    // MARK: - Permission Checks
    func canEditTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.createdBy == currentUser.id { return true }
        if task.assignedTo == currentUser.id { return task.assigneeCanEdit }
        if let row = collaborators.first(where: { $0.targetId == task.id && $0.subjectId == currentUser.id }) {
            return row.collaboratorCanEdit
        }
        return false
    }

    func canCompleteTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.createdBy == currentUser.id { return true }
        if task.assignedTo == currentUser.id { return task.assigneeCanComplete }
        if let row = collaborators.first(where: { $0.targetId == task.id && $0.subjectId == currentUser.id }) {
            return row.collaboratorCanComplete
        }
        return false
    }

    func canManageTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return task.createdBy == currentUser.id
    }

    /// Creator, assignee, or collaborator edge.
    func isParticipatingInTask(_ task: TaskDetailed) -> Bool {
        guard let uid = authManager.currentUser?.id else { return false }
        if task.createdBy == uid { return true }
        if task.assignedTo == uid { return true }
        return collaborators.contains { $0.subjectId == uid && $0.targetId == task.id }
    }

    func canRequestToJoinTask(_ task: TaskDetailed) -> Bool {
        guard authManager.currentUser != nil else { return false }
        guard task.status != .completed && task.status != .cancelled else { return false }
        return !isParticipatingInTask(task)
    }

    func loadParticipationRequests(for task: TaskDetailed) async {
        guard canManageTask(task), let uid = authManager.currentUser?.id else {
            pendingParticipationRequests = []
            return
        }
        do {
            let rows = try await store.pendingTaskParticipationRequests(taskId: task.id, creatorUserId: uid)
            pendingParticipationRequests = rows.map { row in
                PendingParticipationRequestRow(
                    notificationId: row.notificationId,
                    requesterId: row.requesterId,
                    requesterDisplayName: getUserName(row.requesterId)
                )
            }
        } catch {
            pendingParticipationRequests = []
        }
    }

    func requestToJoinTask(_ task: TaskDetailed) async {
        guard let uid = authManager.currentUser?.id else { return }
        let rawName = authManager.currentUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = rawName.isEmpty ? (authManager.currentUser?.email ?? "Someone") : rawName
        isSendingParticipationRequest = true
        participationRequestSubmitFailedMessage = nil
        defer { isSendingParticipationRequest = false }
        do {
            try await store.requestTaskParticipation(
                taskId: task.id,
                taskTitle: task.title,
                creatorId: task.createdBy,
                requesterId: uid,
                requesterDisplayName: name
            )
            didSendParticipationRequest = true
        } catch {
            if let te = error as? TaskError, case .duplicateParticipationRequest = te {
                participationRequestSubmitFailedMessage = te.errorDescription
            } else {
                participationRequestSubmitFailedMessage = error.localizedDescription
            }
        }
    }

    func approveParticipationRequest(_ row: PendingParticipationRequestRow, task: TaskDetailed) async {
        guard let uid = authManager.currentUser?.id else { return }
        isResolvingParticipationRequest = true
        defer { isResolvingParticipationRequest = false }
        do {
            try await store.approveTaskParticipationRequest(
                notificationId: row.notificationId,
                taskId: task.id,
                requesterId: row.requesterId,
                creatorId: uid
            )
            await loadCollaborators(for: task)
            await loadParticipationRequests(for: task)
        } catch {
            handleError(error, context: "approving participation")
        }
    }

    func declineParticipationRequest(_ row: PendingParticipationRequestRow, task: TaskDetailed) async {
        isResolvingParticipationRequest = true
        defer { isResolvingParticipationRequest = false }
        do {
            try await store.declineTaskParticipationRequest(notificationId: row.notificationId)
            await loadParticipationRequests(for: task)
        } catch {
            handleError(error, context: "declining participation request")
        }
    }

    /// Creator or assignee (when they have edit permission) can manage participant permissions.
    func canManageParticipantPermissions(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.createdBy == currentUser.id { return true }
        if task.assignedTo == currentUser.id { return task.assigneeCanEdit }
        return false
    }

    func canLeaveTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.assignedTo == currentUser.id, task.createdBy != currentUser.id {
            return task.assigneeCanLeave
        }
        if let row = collaborators.first(where: { $0.targetId == task.id && $0.subjectId == currentUser.id }) {
            return row.collaboratorCanLeave
        }
        return false
    }

    func isTaskCreator(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return task.createdBy == currentUser.id
    }

    // MARK: - Leave Task
    func leaveTask(_ task: TaskDetailed) async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            if task.assignedTo == currentUser.id, task.createdBy != currentUser.id {
                try await store.unassignTask(task.id, by: currentUser.id)
                let created = try await store.addTaskComment(
                    taskId: task.id,
                    text: "\(getUserName(currentUser.id)) left the task",
                    by: currentUser.id,
                    photoUrl: nil
                )
                taskUpdates.append(created)
            } else if let row = collaborators.first(where: { $0.subjectId == currentUser.id && $0.targetId == task.id }) {
                try await store.removeCollaborator(row.id)
                let created = try await store.addTaskComment(
                    taskId: task.id,
                    text: "\(getUserName(currentUser.id)) left the task",
                    by: currentUser.id,
                    photoUrl: nil
                )
                taskUpdates.append(created)
                await loadCollaborators(for: task)
            }
        } catch {
            handleError(error, context: "leaving task")
        }
    }

    // MARK: - Update Permissions
    func updatePermissions(for task: TaskDetailed, canEdit: Bool, canComplete: Bool, canLeave: Bool, canInvite: Bool) async {
        do {
            guard var obj = try await store.object(id: task.id) else { return }
            obj.assigneeCanEdit = canEdit
            obj.assigneeCanComplete = canComplete
            obj.assigneeCanLeave = canLeave
            obj.assigneeCanInvite = canInvite
            obj.updatedAt = .now
            try await store.update(obj)
        } catch {
            handleError(error, context: "updating permissions")
        }
    }

    /// Debounced persist for one collaborator edge (Manage sheet collaborator toggles).
    func scheduleCollaboratorPermissionsSave(
        for task: TaskDetailed,
        collaboratorId: UUID,
        canEdit: Bool,
        canComplete: Bool,
        canLeave: Bool,
        canInvite: Bool
    ) {
        pendingCollaboratorPermissionValues[collaboratorId] = CollaboratorPermissionState(
            canEdit: canEdit,
            canComplete: canComplete,
            canLeave: canLeave,
            canInvite: canInvite
        )
        pendingCollaboratorPermissionTasks[collaboratorId]?.cancel()
        pendingCollaboratorPermissionTasks[collaboratorId] = _Concurrency.Task { [weak self] in
            try? await _Concurrency.Task.sleep(nanoseconds: 400_000_000)
            guard let self else { return }
            await self.persistCollaboratorPermissions(
                for: task,
                collaboratorId: collaboratorId,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave,
                canInvite: canInvite
            )
        }
    }

    private func persistCollaboratorPermissions(
        for task: TaskDetailed,
        collaboratorId: UUID,
        canEdit: Bool,
        canComplete: Bool,
        canLeave: Bool,
        canInvite: Bool
    ) async {
        do {
            try await store.updateCollaboratorPermissions(
                collaboratorId,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave,
                canInvite: canInvite
            )
            pendingCollaboratorPermissionTasks[collaboratorId] = nil
            pendingCollaboratorPermissionValues[collaboratorId] = nil
            await loadCollaborators(for: task)
        } catch {
            pendingCollaboratorPermissionTasks[collaboratorId] = nil
            handleError(error, context: "updating collaborator permissions")
        }
    }

    func flushPendingCollaboratorPermissionSaves(for task: TaskDetailed) async {
        let pending = pendingCollaboratorPermissionValues
        guard !pending.isEmpty else { return }

        for t in pendingCollaboratorPermissionTasks.values {
            t.cancel()
        }
        pendingCollaboratorPermissionTasks.removeAll()

        for (collaboratorId, state) in pending {
            await persistCollaboratorPermissions(
                for: task,
                collaboratorId: collaboratorId,
                canEdit: state.canEdit,
                canComplete: state.canComplete,
                canLeave: state.canLeave,
                canInvite: state.canInvite
            )
        }
    }

    // MARK: - Formatting Helpers
    func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    func formattedDueDate(_ date: Date, isOverdue: Bool) -> String {
        let formatted = formattedDate(date)
        return isOverdue ? "⚠️ \(formatted)" : formatted
    }

    // MARK: - Error Handling
    func clearError() {
        errorMessage = nil
    }

    private func handleError(_ error: Error, context: String) {
        if error is CancellationError { return }
        let lowered = error.localizedDescription.lowercased()
        if lowered == "cancelled" || lowered.contains("cancelled") { return }
        let message = "Error \(context): \(error.localizedDescription)"
        if errorMessage == nil {
            errorMessage = message
        }
    }

    // MARK: - User Information Methods
    var currentUserInitials: String {
        guard let currentUser = authManager.currentUser else { return "?" }
        return getUserInitials(currentUser.id)
    }

    func fetchUserIfNeeded(userId: UUID) async -> User? {
        if let cached = userCache[userId] { return cached }
        do {
            let user = try await store.lookupUser(userId)
            if let user {
                userCache[userId] = user
            }
            return user
        } catch {
            debugLog("TaskDetailViewModel: Failed to fetch user for id \(userId): \(error)")
            return nil
        }
    }

    func getUserInitials(_ userId: UUID) -> String {
        if let cached = userCache[userId] {
            let first = cached.firstName?.first.map { String($0) } ?? ""
            let last = cached.lastName?.first.map { String($0) } ?? ""
            return (first + last).uppercased().isEmpty ? "?" : (first + last).uppercased()
        }
        return "?"
    }

    func getUserName(_ userId: UUID) -> String {
        if let cached = userCache[userId] {
            return cached.displayName
        }
        return "Team Member"
    }

    func getUserAvatarUrl(_ userId: UUID) -> String? {
        if let cached = userCache[userId] {
            return cached.fullAvatarUrl
        }
        return nil
    }

    private func generateInitialsFromId(_ userId: UUID) -> String {
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        let uuidString = userId.uuidString.replacingOccurrences(of: "-", with: "")
        let firstIndex = abs(uuidString.hash) % letters.count
        let secondIndex = abs(uuidString.dropFirst().hash) % letters.count

        let firstLetter = letters[letters.index(letters.startIndex, offsetBy: firstIndex)]
        let secondLetter = letters[letters.index(letters.startIndex, offsetBy: secondIndex)]

        return "\(firstLetter)\(secondLetter)"
    }

    // MARK: - Time Formatting
    func relativeTimeString(_ date: Date) -> String {
        let now = Date()
        let timeInterval = now.timeIntervalSince(date)

        if timeInterval < 60 {
            return "Just now"
        } else if timeInterval < 3600 {
            let minutes = Int(timeInterval / 60)
            return "\(minutes)m ago"
        } else if timeInterval < 86400 {
            let hours = Int(timeInterval / 3600)
            return "\(hours)h ago"
        } else if timeInterval < 604800 {
            let days = Int(timeInterval / 86400)
            return "\(days)d ago"
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
    }

    // MARK: - Inline Comment Methods
    func addComment(to task: TaskDetailed) async {
        let trimmed = newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !attachments.isEmpty else { return }
        guard let currentUser = authManager.currentUser else { return }

        isSubmittingComment = true
        defer { isSubmittingComment = false }

        let toSend = Array(attachments.prefix(Self.maxAttachmentsPerMessage))

        var storagePaths: [String] = []
        do {
            if !toSend.isEmpty {
                let orgId = try await orgId(for: task)
                for attachment in toSend {
                    let created = try await uploadAndAddTaskAttachment(
                        taskId: task.id,
                        orgId: orgId,
                        data: attachment.data,
                        fileName: attachment.fileName,
                        fileType: attachment.fileType,
                        by: currentUser.id
                    )
                    if let path = created.filePath?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty {
                        storagePaths.append(path)
                    }
                }
            }
        } catch {
            debugLog("❌ TaskDetailViewModel: Error uploading attachment: \(error)")
            handleError(error, context: "uploading attachment")
            return
        }

        do {
            guard !trimmed.isEmpty || !storagePaths.isEmpty else { return }

            if storagePaths.isEmpty {
                let createdUpdate = try await store.addTaskComment(
                    taskId: task.id,
                    text: trimmed,
                    by: currentUser.id,
                    photoUrl: nil
                )
                taskUpdates.append(createdUpdate)
            } else {
                // Timeline events only carry one `photo_url` each — same pattern as `WorkSessionCoordinator` for multiple photos.
                let first = try await store.addTaskComment(
                    taskId: task.id,
                    text: trimmed,
                    by: currentUser.id,
                    photoUrl: storagePaths[0]
                )
                taskUpdates.append(first)
                for path in storagePaths.dropFirst() {
                    let extra = try await store.addTaskComment(
                        taskId: task.id,
                        text: "",
                        by: currentUser.id,
                        photoUrl: path
                    )
                    taskUpdates.append(extra)
                }
            }

            newCommentText = ""
            clearAttachments()
        } catch {
            debugLog("❌ TaskDetailViewModel: Error adding comment: \(error)")
            handleError(error, context: "adding comment")
        }
    }

    // MARK: - Comment CRUD
    func updateComment(_ update: Evt, newContent: String) async {
        guard update.updateDisplay == .comment else { return }
        do {
            try await store.editTaskComment(eventId: update.id, newText: newContent)
            if let idx = taskUpdates.firstIndex(where: { $0.id == update.id }) {
                var u = taskUpdates[idx]
                u.payload["content"] = .string(newContent)
                u.payload["edited"] = .bool(true)
                taskUpdates[idx] = u
            }
        } catch {
            handleError(error, context: "updating comment")
        }
    }

    func deleteComment(_ update: Evt) async {
        guard update.updateDisplay == .comment else { return }
        do {
            try await store.deleteTaskComment(eventId: update.id)
            taskUpdates.removeAll { $0.id == update.id }
        } catch {
            handleError(error, context: "deleting comment")
        }
    }

    // MARK: - Pinning
    func togglePin(_ update: Evt, for task: TaskDetailed) {
        if pinnedMessageIds.contains(update.id) {
            pinnedMessageIds.remove(update.id)
        } else {
            pinnedMessageIds.insert(update.id)
        }
        pinnedStore.savePins(Array(pinnedMessageIds), for: task.id)
    }

    func isPinned(_ id: UUID) -> Bool { pinnedMessageIds.contains(id) }

    func isCurrentUser(_ userId: UUID) -> Bool {
        authManager.currentUser?.id == userId
    }

    func addAttachment(data: Data, fileName: String, fileType: String) {
        guard attachments.count < Self.maxAttachmentsPerMessage else { return }
        attachments.append(NewAttachment(data: data, fileName: fileName, fileType: fileType))
    }

    func removeStagingAttachment(id: UUID) {
        attachments.removeAll { $0.id == id }
    }

    func reportTaskThreadComposerBarHeight(_ height: CGFloat) {
        let h = max(56, height)
        guard abs(taskThreadComposerBarMeasuredHeight - h) > 0.5 else { return }
        taskThreadComposerBarMeasuredHeight = h
    }

    /// Clears the message field and staged files (e.g. when leaving the orb task composer or switching tasks).
    func clearStagingComposer() {
        newCommentText = ""
        attachments.removeAll()
        taskThreadComposerBarMeasuredHeight = 56
    }

    func clearAttachments() {
        attachments.removeAll()
    }

    // MARK: - Attachment Actions
    func downloadAttachment(_ attachment: Obj) {
        if let url = getAttachmentURL(attachment) {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
            return
        }
        _Concurrency.Task { if let signed = await getSignedAttachmentURL(attachment) { DispatchQueue.main.async { UIApplication.shared.open(signed) } } }
    }

    func deleteAttachment(_ attachment: Obj, for task: TaskDetailed) async {
        do {
            try await store.deleteTaskAttachment(attachment.id)
            if let fp = attachment.filePath {
                previewURLCache[fp] = nil
                AttachmentPreviewCache.shared.remove(forFilePath: fp)
            }
            await loadTaskAttachments(for: task)
        } catch {
            handleError(error, context: "deleting attachment")
        }
    }

    func renameAttachment(_ attachment: Obj, newFileName: String, for task: TaskDetailed) async {
        do {
            guard var updated = try await store.object(id: attachment.id) else { return }
            updated.fileName = newFileName
            updated.name = newFileName
            try await store.update(updated)
            if let idx = taskAttachments.firstIndex(where: { $0.id == updated.id }) {
                taskAttachments[idx] = updated
            }
        } catch {
            handleError(error, context: "renaming attachment")
        }
    }

    /// Directly upload a file to the task and refresh the attachments list
    func uploadFileDirectly(to task: TaskDetailed, data: Data, fileName: String, fileType: String) async {
        guard let currentUser = authManager.currentUser else { return }
        isUploadingAttachment = true
        defer { isUploadingAttachment = false }
        do {
            let orgId = try await orgId(for: task)
            let created = try await uploadAndAddTaskAttachment(
                taskId: task.id,
                orgId: orgId,
                data: data,
                fileName: fileName,
                fileType: fileType,
                by: currentUser.id
            )
            await loadTaskAttachments(for: task)
            uploadSuccessMessage = "Uploaded \(created.fileName ?? fileName)"
        } catch {
            debugLog("❌ TaskDetailViewModel: Direct upload failed: \(error)")
            handleError(error, context: "uploading attachment")
        }
    }

    func getAttachmentURL(_ attachment: Obj) -> URL? {
        guard let path = attachment.filePath else { return nil }
        do {
            return try SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .getPublicURL(path: path)
        } catch {
            debugLog("TaskDetailViewModel: getPublicURL failed: \(error)")
            return nil
        }
    }

    private func isImageType(_ type: String) -> Bool {
        let t = type.lowercased()
        if t.contains("image/") { return true }
        return t.contains("jpeg") || t.contains("jpg") || t.contains("png") || t.contains("heic") || t.contains("heif") || t.contains("tiff") || t.contains("bmp") || t.contains("gif")
    }

    func getSignedAttachmentURL(_ attachment: Obj, expiresIn: Int = 3600) async -> URL? {
        guard let path = attachment.filePath else { return nil }
        do {
            return try await SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .createSignedURL(path: path, expiresIn: expiresIn)
        } catch {
            debugLog("TaskDetailViewModel: createSignedURL failed: \(error)")
            return nil
        }
    }

    /// Prefer a signed URL for previews (works for both public and private buckets).
    /// Falls back to a public URL if signing fails.
    func getBestAttachmentURLForPreview(_ attachment: Obj) async -> URL? {
        guard let fp = attachment.filePath else { return nil }
        if let cached = previewURLCache[fp] {
            return cached
        }
        if let signed = await getSignedAttachmentURL(attachment) {
            previewURLCache[fp] = signed
            return signed
        }
        let publicURL = getAttachmentURL(attachment)
        if let url = publicURL {
            previewURLCache[fp] = url
        }
        return publicURL
    }

    // MARK: - Image transformation helpers (Supabase render endpoints)
    private func buildPublicRenderURL(base: URL, bucket: String, path: String, width: Int, height: Int?, quality: Int) -> URL? {
        var components = URLComponents()
        components.scheme = base.scheme
        components.host = base.host
        components.port = base.port
        components.path = "/storage/v1/render/image/public/\(bucket)/\(path)"
        var items: [URLQueryItem] = [URLQueryItem(name: "width", value: String(width)), URLQueryItem(name: "quality", value: String(quality))]
        if let h = height { items.append(URLQueryItem(name: "height", value: String(h))) }
        components.queryItems = items
        return components.url
    }

    private func buildSignedRenderURL(base: URL, token: String, width: Int, height: Int?, quality: Int) -> URL? {
        var components = URLComponents()
        components.scheme = base.scheme
        components.host = base.host
        components.port = base.port
        components.path = "/storage/v1/render/image/sign/\(token)"
        var items: [URLQueryItem] = [URLQueryItem(name: "width", value: String(width)), URLQueryItem(name: "quality", value: String(quality))]
        if let h = height { items.append(URLQueryItem(name: "height", value: String(h))) }
        components.queryItems = items
        return components.url
    }

    func getThumbnailURL(for attachment: Obj, targetSize: CGSize) async -> URL? {
        guard isImageType(attachment.fileType ?? "") else { return await getBestAttachmentURLForPreview(attachment) }
        let publicURL = getAttachmentURL(attachment)
        let signedURL = publicURL == nil ? await getSignedAttachmentURL(attachment) : nil
        let baseURL = publicURL ?? signedURL
        guard let baseURL = baseURL else { return nil }
        let scale = Int(UIScreen.main.scale)
        let maxDim = Int(max(targetSize.width, targetSize.height).rounded()) * max(1, scale)
        if let signed = signedURL,
           let comps = URLComponents(url: signed, resolvingAgainstBaseURL: false),
           let token = comps.queryItems?.first(where: { $0.name == "token" })?.value,
           let render = buildSignedRenderURL(base: baseURL, token: token, width: maxDim, height: maxDim, quality: 65) {
            return render
        }
        if let publicURL {
            let bucket = "task-attachments"
            let path = attachment.filePath?.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? attachment.filePath ?? ""
            if let render = buildPublicRenderURL(base: publicURL, bucket: bucket, path: path, width: maxDim, height: maxDim, quality: 65) {
                return render
            }
        }
        return await getBestAttachmentURLForPreview(attachment)
    }

    func getSizedImageURL(for attachment: Obj, maxDimension: CGFloat, quality: Int = 80) async -> URL? {
        guard isImageType(attachment.fileType ?? "") else { return await getBestAttachmentURLForPreview(attachment) }
        let publicURL = getAttachmentURL(attachment)
        let signedURL = publicURL == nil ? await getSignedAttachmentURL(attachment) : nil
        let baseURL = publicURL ?? signedURL
        guard let baseURL = baseURL else { return nil }
        let dim = Int(maxDimension.rounded())
        if let signed = signedURL,
           let comps = URLComponents(url: signed, resolvingAgainstBaseURL: false),
           let token = comps.queryItems?.first(where: { $0.name == "token" })?.value,
           let render = buildSignedRenderURL(base: baseURL, token: token, width: dim, height: dim, quality: quality) {
            return render
        }
        if let publicURL {
            let bucket = "task-attachments"
            let path = attachment.filePath?.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? attachment.filePath ?? ""
            if let render = buildPublicRenderURL(base: publicURL, bucket: bucket, path: path, width: dim, height: dim, quality: quality) {
                return render
            }
        }
        return await getBestAttachmentURLForPreview(attachment)
    }
}

// MARK: - Progress Updates
extension TaskDetailViewModel {
    func setProgress(_ percent: Int, for task: TaskDetailed) async {
        let clamped = max(0, min(100, percent))
        progressPercent = clamped
        progressSaveTask?.cancel()
        progressSaveTask = _Concurrency.Task { [weak self] in
            try? await _Concurrency.Task.sleep(nanoseconds: 350_000_000)
            guard let self = self else { return }
            guard let currentUser = self.authManager.currentUser else { return }
            do {
                let orgId = try await self.orgId(for: task)
                try await self.store.setTaskProgress(task.id, percent: Double(clamped), estimatedHours: nil, actualHours: nil)
                let evt = Evt(
                    objectId: task.id,
                    orgId: orgId,
                    type: .hoursLogged,
                    actorId: currentUser.id,
                    payload: [
                        "content": .string("Progress updated to \(clamped)%"),
                        "new_value": .string(String(clamped)),
                    ]
                )
                try await self.store.insert(evt)
                await MainActor.run {
                    self.taskUpdates.append(evt)
                }
            } catch is CancellationError {
            } catch {
                await MainActor.run {
                    self.handleError(error, context: "saving progress")
                }
            }
        }
    }

    func updateProgressAutomatically(total: Double, addToday: Double, for task: TaskDetailed) async {
        let currentActual = task.actualHours ?? 0
        let newActual = max(0, currentActual + addToday)
        let percent = total > 0 ? Int(min(100, ((newActual / total) * 100).rounded())) : 0
        progressPercent = percent
        progressSaveTask?.cancel()
        progressSaveTask = _Concurrency.Task { [weak self] in
            try? await _Concurrency.Task.sleep(nanoseconds: 200_000_000)
            guard let self = self else { return }
            guard let currentUser = self.authManager.currentUser else { return }
            do {
                try await self.store.setTaskProgress(
                    task.id,
                    percent: Double(percent),
                    estimatedHours: total,
                    actualHours: newActual
                )
                let orgId = try await self.orgId(for: task)
                let actualStr = String(format: "%.2f", newActual)
                let totalStr = String(format: "%.2f", total)
                let contentText = "Progress updated to \(percent)% (\(actualStr)/\(totalStr))"
                let evt = Evt(
                    objectId: task.id,
                    orgId: orgId,
                    type: .hoursLogged,
                    actorId: currentUser.id,
                    payload: [
                        "content": .string(contentText),
                        "new_value": .string(String(percent)),
                    ]
                )
                try await self.store.insert(evt)
                await MainActor.run {
                    self.taskUpdates.append(evt)
                }
            } catch is CancellationError {
            } catch {
                await MainActor.run { self.handleError(error, context: "saving progress") }
            }
        }
    }
}

// MARK: - Work Sessions
extension TaskDetailViewModel {

    /// Whether **this user** has an in-flight work session on `taskId` (reads `TaskWorkSessionStore`, not cached `activeSessionStart`).
    func isTaskSessionActive(for taskId: UUID) -> Bool {
        let me = authManager.currentUser?.id
        return TaskWorkSessionStore.isLocalWorkSessionActiveOnDisk(for: taskId, currentUserId: me)
    }

    var completedSessions: [Evt] {
        taskUpdates.filter { $0.updateDisplay == .workSession }
    }

    var sessionCount: Int {
        completedSessions.count + (activeSessionStart != nil ? 1 : 0)
    }

    var totalTimeLogged: TimeInterval {
        completedSessions.compactMap(\.hoursLoggedValue).reduce(0) { $0 + $1 * 3600 }
    }

    func startTaskSession(for task: TaskDetailed, sessionNote: String, beforePhotos: [UIImage]) async {
        do {
            try await WorkSessionCoordinator.beginSession(
                taskId: task.id,
                workDescription: sessionNote,
                photos: beforePhotos
            )
            loadSessionState(for: task.id)
            await loadTaskAttachments(for: task)
            await loadTaskUpdates(for: task)
        } catch {
            handleError(error, context: "starting session")
        }
    }

    @discardableResult
    func endTaskSession(
        for task: TaskDetailed,
        workDone: String,
        challenges: String,
        markTaskComplete: Bool,
        photos: [UIImage],
        documents: [WorkSessionEndDocument] = []
    ) async -> Bool {
        loadSessionState(for: task.id)
        guard activeSessionStart != nil else { return false }
        guard authManager.currentUser != nil else { return false }

        do {
            try await WorkSessionCoordinator.endSession(
                taskId: task.id,
                workDone: workDone,
                challenges: challenges,
                markTaskComplete: markTaskComplete,
                photos: photos,
                documents: documents
            )
        } catch {
            handleError(error, context: "recording work session")
            return false
        }

        activeSessionStart = nil
        activeSessionNumber = 0
        loadSessionState(for: task.id)
        await loadTaskUpdates(for: task)
        await loadTaskAttachments(for: task)
        return true
    }

    /// - Parameter timeline: When non-nil (e.g. Plan orb with a dedicated VM), used to rehydrate local session state after sign-out cleared `UserDefaults`. Defaults to `taskUpdates`.
    func loadSessionState(for taskId: UUID, timeline: [Evt]? = nil) {
        WorkSessionCoordinator.rehydrateLocalSessionIfNeeded(taskId: taskId, events: timeline ?? taskUpdates)
        TaskWorkSessionStore.shared.publishFromDisk()
        let store = TaskWorkSessionStore.shared
        let me = authManager.currentUser?.id
        guard store.isLocalWorkSessionActive(for: taskId, currentUserId: me),
              let start = store.sessionStartedAt else {
            activeSessionStart = nil
            activeSessionNumber = 0
            return
        }
        activeSessionStart = start
        activeSessionNumber = store.activeSessionNumber
    }

    func loadEndRequirements(for taskId: UUID) {
        requirePhotoOnEnd = UserDefaults.standard.bool(forKey: "fezer.endReq.photo.\(taskId.uuidString)")
        requireCommentOnEnd = UserDefaults.standard.bool(forKey: "fezer.endReq.comment.\(taskId.uuidString)")
    }

    func saveEndRequirements(for taskId: UUID) {
        UserDefaults.standard.set(requirePhotoOnEnd, forKey: "fezer.endReq.photo.\(taskId.uuidString)")
        UserDefaults.standard.set(requireCommentOnEnd, forKey: "fezer.endReq.comment.\(taskId.uuidString)")
    }

}
