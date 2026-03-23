import Foundation
import SwiftUI
import Combine
import PDFKit
import ImageIO

// MARK: - Home Access: Task Detail ViewModel
/// ViewModel for TaskDetailSheet - Contains only task detail business logic
@MainActor
class TaskDetailViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var taskUpdates: [FezerTaskUpdate] = []
    @Published var checklistItems: [TaskChecklistItem] = []
    @Published var checklistItemAttachments: [UUID: [TaskChecklistItemAttachment]] = [:]
    @Published var taskAttachments: [TaskAttachment] = []
    @Published var isLoadingAttachments: Bool = false
    @Published var childTasks: [TaskDetailed] = []
    @Published var isLoadingChildTasks: Bool = false
    @Published var progressPercent: Int = 0
    @Published var collaborators: [TaskCollaborator] = []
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
    struct NewAttachment {
        let data: Data
        let fileName: String
        let fileType: String // MIME type
    }
    @Published var attachments: [NewAttachment] = []

    // MARK: - Upload UI State
    @Published var isUploadingAttachment: Bool = false
    @Published var isUploadingChecklistItemAttachment: Bool = false
    @Published var uploadSuccessMessage: String? = nil
    private var progressSaveTask: Task<Void, Never>? = nil
    
    // User cache for performance (now stores User)
    private var userCache: [UUID: User] = [:]
    
    // Cache resolved preview URLs to avoid regenerating signed links repeatedly
    private var previewURLCache: [String: URL] = [:] // key: attachment.filePath
    private var thumbnailPrefetchTask: Task<Void, Never>? = nil
    /// Debounced saves for per-collaborator permission rows (key = `task_collaborators.id`)
    private var pendingCollaboratorPermissionTasks: [UUID: Task<Void, Never>] = [:]
    private var pendingCollaboratorPermissionValues: [UUID: CollaboratorPermissionState] = [:]

    private struct CollaboratorPermissionState {
        let canEdit: Bool
        let canComplete: Bool
        let canLeave: Bool
    }

    // MARK: - Pins (client-side persistence for now)
    private let pinnedStore = PinnedMessagesStore()
    @Published var pinnedMessageIds: Set<UUID> = []
    
    // MARK: - Parent Task (breadcrumb)
    @Published var parentTask: TaskDetailed?

    // MARK: - Task Detail Data Loading
    func loadTaskData(for task: TaskDetailed) async {
        isLoading = true
        errorMessage = nil
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadTaskUpdates(for: task) }
            group.addTask { await self.loadChecklistItems(for: task) }
            group.addTask { await self.loadTaskAttachments(for: task) }
            group.addTask { await self.loadCollaborators(for: task) }
            group.addTask { await self.loadChildTasks(for: task) }
            group.addTask { await self.loadParentTask(for: task) }
        }
        
        pinnedMessageIds = pinnedStore.loadPins(for: task.id)
        loadSessionState(for: task.id)
        loadEndRequirements(for: task.id)
        isLoading = false
    }

    private func loadParentTask(for task: TaskDetailed) async {
        guard let parentId = task.parentTaskId else {
            parentTask = nil
            return
        }
        do {
            parentTask = try await taskService.fetchTask(id: parentId)
        } catch {
            parentTask = nil
        }
    }
    
    func loadTaskUpdates(for task: TaskDetailed) async {
        do {
            // Fetch newest first from backend, then present ascending (oldest first) so latest is at bottom
            let updates = try await taskService.fetchTaskUpdates(for: task.id)
            taskUpdates = updates.sorted { $0.createdAt < $1.createdAt }
            // Prefer value from task.progress column; fall back to newest progress update
            if let columnProgress = task.progress {
                progressPercent = max(0, min(100, Int(columnProgress)))
            } else if let lastProgress = updates.first(where: { $0.updateType == .progress }),
                      let value = lastProgress.newValue,
                      let percent = Int(value) {
                progressPercent = max(0, min(100, percent))
            } else {
                progressPercent = 0
            }
        } catch {
            print("❌ TaskDetailViewModel: Error loading task updates: \(error)")
            handleError(error, context: "loading task updates")
        }
    }
    
    private func loadChecklistItems(for task: TaskDetailed) async {
        do {
            let items = try await taskService.fetchChecklistItems(for: task.id)
            checklistItems = items
            await loadChecklistItemAttachments(for: items)
        } catch {
            print("❌ TaskDetailViewModel: Error loading checklist items: \(error)")
            handleError(error, context: "loading checklist items")
        }
    }

    func loadChecklistItemAttachments(for items: [TaskChecklistItem]) async {
        var result: [UUID: [TaskChecklistItemAttachment]] = [:]
        await withTaskGroup(of: (UUID, [TaskChecklistItemAttachment]).self) { group in
            for item in items {
                group.addTask {
                    do {
                        let atts = try await self.taskService.fetchChecklistItemAttachments(for: item.id)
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
            let children = try await taskService.fetchChildTasks(parentId: task.id)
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
        let completed = childTasks.filter { $0.status == .completed }.count
        return (completed, childTasks.count)
    }

    // MARK: - Infinite Nesting: Create Child Task
    @Published var childTaskCounts: [UUID: Int] = [:]

    func createChildTask(title: String, for parent: TaskDetailed) async -> TaskDetailed? {
        guard let currentUser = authManager.currentUser else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let newTask = FezerTask(
            title: trimmed,
            parentTaskId: parent.id,
            companyId: parent.companyId,
            priority: parent.priority,
            status: .upcoming,
            createdBy: currentUser.id
        )
        do {
            let created = try await taskService.createTask(newTask)
            await reloadChildTasks(for: parent)
            let detailed = TaskDetailed(
                id: created.id,
                title: created.title,
                description: created.description,
                categoryId: created.categoryId,
                projectId: created.projectId,
                parentTaskId: created.parentTaskId,
                companyId: created.companyId,
                priority: created.priority,
                status: created.status,
                assignedTo: created.assignedTo,
                createdBy: created.createdBy,
                dueDate: created.dueDate,
                completedAt: created.completedAt,
                estimatedHours: created.estimatedHours,
                actualHours: created.actualHours,
                progress: created.progress,
                location: created.location,
                safetyRequirements: created.safetyRequirements,
                materialsNeeded: created.materialsNeeded,
                dependencies: created.dependencies,
                createdAt: created.createdAt,
                updatedAt: created.updatedAt,
                isActive: created.isActive
            )
            return detailed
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
                group.addTask { [taskService] in
                    let progress = try? await taskService.fetchChildTaskProgress(parentId: child.id)
                    return (child.id, progress?.total ?? 0)
                }
            }
            for await (id, count) in group {
                counts[id] = count
            }
        }
        childTaskCounts = counts
    }

    func renameChildTask(_ child: TaskDetailed, newTitle: String, parent: TaskDetailed) async {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != child.title else { return }
        var updated = child
        updated.title = trimmed
        _ = await TaskManagerService.shared.updateTask(updated)
        await reloadChildTasks(for: parent)
    }
    
    // MARK: - Checklist Actions
    func addChecklistItem(to task: TaskDetailed) async {
        let text = newChecklistText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        do {
            let item = TaskChecklistItem(taskId: task.id, itemText: text, sortOrder: checklistItems.count)
            let created = try await taskService.addChecklistItem(item)
            checklistItems.append(created)
            newChecklistText = ""
            await syncChecklistProgress(taskId: task.id)
        } catch {
            handleError(error, context: "adding checklist item")
        }
    }

    func toggleChecklistCompletion(_ item: TaskChecklistItem) async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let updated = try await taskService.toggleChecklistItem(item, completedBy: currentUser.id)
            if let idx = checklistItems.firstIndex(where: { $0.id == updated.id }) {
                checklistItems[idx] = updated
            }
            await syncChecklistProgress(taskId: item.taskId)
        } catch {
            handleError(error, context: "toggling checklist item")
        }
    }
    
    func updateChecklistItem(_ item: TaskChecklistItem, itemText: String) async {
        let text = itemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        do {
            let updated = try await taskService.updateChecklistItem(item, itemText: text)
            if let idx = checklistItems.firstIndex(where: { $0.id == updated.id }) {
                checklistItems[idx] = updated
            }
        } catch {
            handleError(error, context: "updating checklist item")
        }
    }

    func updateChecklistItemComment(_ item: TaskChecklistItem, comment: String?) async {
        do {
            let updated = try await taskService.updateChecklistItemComment(item, comment: comment?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true ? nil : comment)
            if let idx = checklistItems.firstIndex(where: { $0.id == updated.id }) {
                checklistItems[idx] = updated
            }
        } catch {
            handleError(error, context: "updating checklist item comment")
        }
    }

    func uploadChecklistItemAttachment(item: TaskChecklistItem, data: Data, fileName: String, fileType: String) async {
        isUploadingChecklistItemAttachment = true
        defer { isUploadingChecklistItemAttachment = false }
        do {
            let created = try await taskService.uploadChecklistItemAttachment(
                checklistItemId: item.id,
                fileData: data,
                fileName: fileName,
                fileType: fileType
            )
            checklistItemAttachments[item.id, default: []].append(created)
            uploadSuccessMessage = "Attached \(created.fileName)"
        } catch {
            handleError(error, context: "attaching file to checklist item")
        }
    }

    func deleteChecklistItemAttachment(_ attachment: TaskChecklistItemAttachment) async {
        do {
            try await taskService.deleteChecklistItemAttachment(attachment)
            checklistItemAttachments[attachment.checklistItemId]?.removeAll { $0.id == attachment.id }
        } catch {
            handleError(error, context: "removing attachment")
        }
    }

    func getChecklistItemAttachmentURL(_ attachment: TaskChecklistItemAttachment) -> URL? {
        do {
            return try SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .getPublicURL(path: attachment.filePath)
        } catch { return nil }
    }

    func getSignedChecklistItemAttachmentURL(_ attachment: TaskChecklistItemAttachment, expiresIn: Int = 3600) async -> URL? {
        do {
            return try await SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .createSignedURL(path: attachment.filePath, expiresIn: expiresIn)
        } catch { return nil }
    }
    
    func deleteChecklistItem(_ item: TaskChecklistItem) async {
        let taskId = item.taskId
        do {
            try await taskService.deleteChecklistItem(item)
            checklistItems.removeAll { $0.id == item.id }
            checklistItemAttachments.removeValue(forKey: item.id)
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "deleting checklist item")
        }
    }
    
    func assignChecklistItem(_ item: TaskChecklistItem, to userId: UUID?) async {
        do {
            let updated = try await taskService.assignChecklistItem(item, to: userId)
            if let idx = checklistItems.firstIndex(where: { $0.id == updated.id }) {
                checklistItems[idx] = updated
            }
        } catch {
            handleError(error, context: "assigning checklist item")
        }
    }
    
    // MARK: - Bulk Checklist Operations

    func bulkDeleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty else { return }
        do {
            try await taskService.deleteChecklistItems(ids: Array(ids))
            checklistItems.removeAll { ids.contains($0.id) }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "deleting checklist items")
        }
    }

    func bulkCompleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty, let currentUser = authManager.currentUser else { return }
        do {
            try await taskService.setChecklistItemsCompletion(ids: Array(ids), completed: true, completedBy: currentUser.id)
            let now = Date()
            for i in checklistItems.indices where ids.contains(checklistItems[i].id) {
                checklistItems[i] = TaskChecklistItem(
                    id: checklistItems[i].id,
                    taskId: checklistItems[i].taskId,
                    itemText: checklistItems[i].itemText,
                    isCompleted: true,
                    completedBy: currentUser.id,
                    completedAt: now,
                    assignedTo: checklistItems[i].assignedTo,
                    sortOrder: checklistItems[i].sortOrder,
                    comment: checklistItems[i].comment,
                    createdAt: checklistItems[i].createdAt
                )
            }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "completing checklist items")
        }
    }

    func bulkUncompleteChecklistItems(ids: Set<UUID>, taskId: UUID) async {
        guard !ids.isEmpty, let currentUser = authManager.currentUser else { return }
        do {
            try await taskService.setChecklistItemsCompletion(ids: Array(ids), completed: false, completedBy: currentUser.id)
            for i in checklistItems.indices where ids.contains(checklistItems[i].id) {
                checklistItems[i] = TaskChecklistItem(
                    id: checklistItems[i].id,
                    taskId: checklistItems[i].taskId,
                    itemText: checklistItems[i].itemText,
                    isCompleted: false,
                    completedBy: nil,
                    completedAt: nil,
                    assignedTo: checklistItems[i].assignedTo,
                    sortOrder: checklistItems[i].sortOrder,
                    comment: checklistItems[i].comment,
                    createdAt: checklistItems[i].createdAt
                )
            }
            await syncChecklistProgress(taskId: taskId)
        } catch {
            handleError(error, context: "uncompleting checklist items")
        }
    }

    // MARK: - Bulk Import Checklist
    func importChecklistItems(lines: [String], to task: TaskDetailed) async {
        let startIndex = checklistItems.count
        let items = lines.enumerated().map { offset, text in
            TaskChecklistItem(
                taskId: task.id,
                itemText: text,
                sortOrder: startIndex + offset
            )
        }
        do {
            let created = try await taskService.addChecklistItems(items)
            checklistItems.append(contentsOf: created)
        } catch {
            handleError(error, context: "importing checklist items")
        }
        await syncChecklistProgress(taskId: task.id)
    }

    /// Imports pre-built checklist items from the location picker.
    /// Sort orders are rebased to append after existing items.
    func importLocationChecklistItems(_ items: [TaskChecklistItem], to task: TaskDetailed) async {
        let startIndex = checklistItems.count
        let rebased = items.enumerated().map { offset, item in
            TaskChecklistItem(
                id: item.id,
                taskId: task.id,
                itemText: item.itemText,
                sortOrder: startIndex + offset
            )
        }
        do {
            let created = try await taskService.addChecklistItems(rebased)
            checklistItems.append(contentsOf: created)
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
            try await taskService.setTaskProgress(taskId: taskId, percent: percent)
        } catch {
            // silent – progress is a convenience sync
        }
    }
    
    private func loadTaskAttachments(for task: TaskDetailed) async {
        await MainActor.run { isLoadingAttachments = true }
        defer { Task { await MainActor.run { isLoadingAttachments = false } } }
        do {
            let attachments = try await taskService.fetchTaskAttachments(for: task.id)
            let sorted = attachments.sorted { $0.createdAt > $1.createdAt }
            await MainActor.run { self.taskAttachments = sorted }
            // Clean up any DB rows that point to missing storage objects
            await reconcileOrphanedAttachments(for: task)
            // Prefetch a handful of preview URLs to make thumbnails appear instantly
            await prefetchAttachmentPreviewURLs(limit: 12)
        } catch {
            print("❌ TaskDetailViewModel: Error loading task attachments: \(error)")
            handleError(error, context: "loading task attachments")
        }
    }

    /// Remove attachments that no longer exist in storage and best-effort delete their DB rows
    private func reconcileOrphanedAttachments(for task: TaskDetailed) async {
        let current = taskAttachments
        if current.isEmpty { return }
        var missing: [TaskAttachment] = []

        await withTaskGroup(of: (TaskAttachment, Bool).self) { group in
            for att in current {
                group.addTask { [weak self] in
                    guard let self = self else { return (att, true) }
                    // Try to resolve a preview URL (signed preferred)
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

        if missing.isEmpty { return }

        // Remove from UI and caches immediately
        await MainActor.run {
            let ids = Set(missing.map { $0.id })
            self.taskAttachments.removeAll { ids.contains($0.id) }
        }
        for att in missing {
            previewURLCache[att.filePath] = nil
            AttachmentPreviewCache.shared.remove(forFilePath: att.filePath)
        }

        // Best-effort DB cleanup in background (ignore failures)
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            for att in missing {
                do { try await self.taskService.deleteTaskAttachment(att) } catch { }
            }
        }
    }

    // MARK: - Collaborators / Delegation
    func loadCollaborators(for task: TaskDetailed) async {
        do {
            let collabs = try await TaskShareService.shared.fetchCollaboratorsForTask(taskId: task.id)
            await MainActor.run { self.collaborators = collabs }
            // Warm user cache for snappy UI
            await withTaskGroup(of: Void.self) { group in
                for c in collabs { group.addTask { _ = await self.fetchUserIfNeeded(userId: c.userId) } }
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
            try await taskService.assignTask(taskId: task.id, to: userId)
            // Post an inline update so the team has context
            let update = FezerTaskUpdate(
                taskId: task.id,
                updatedBy: currentUser.id,
                updateType: .comment,
                content: {
                    let assigneeName = self.getUserName(userId)
                    let prefix = "Delegated to \(assigneeName)."
                    if let n = note?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty {
                        return prefix + " Note: " + n
                    }
                    return prefix
                }(),
                oldValue: nil,
                newValue: nil,
                photoUrl: nil,
                hoursLogged: nil
            )
            let created = try await taskService.addTaskUpdate(update)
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
        // After URLs are available, pre-generate thumbnails in background for snappy UI
        thumbnailPrefetchTask?.cancel()
        let items = slice
        thumbnailPrefetchTask = Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            for att in items where await self.isImageType(att.fileType) {
                if let thumbURL = await self.getThumbnailURL(for: att, targetSize: CGSize(width: 160, height: 160)) {
                    _ = await AttachmentPreviewCache.shared.thumbnail(for: att, previewURL: thumbURL, targetSize: CGSize(width: 160, height: 160))
                } else if let fallback = await self.getBestAttachmentURLForPreview(att) {
                    _ = await AttachmentPreviewCache.shared.thumbnail(for: att, previewURL: fallback, targetSize: CGSize(width: 160, height: 160))
                }
                if Task.isCancelled { break }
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
            try await taskService.deleteTask(id: task.id)
            print("✅ TaskDetailViewModel: Task deleted successfully")
        } catch {
            print("❌ TaskDetailViewModel: Error deleting task: \(error)")
            handleError(error, context: "deleting task")
        }
    }
    
    // MARK: - Permission Checks
    func canEditTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.createdBy == currentUser.id { return true }
        if task.assignedTo == currentUser.id { return task.assigneeCanEdit }
        if let row = collaborators.first(where: { $0.taskId == task.id && $0.userId == currentUser.id }) {
            return row.canEdit
        }
        return false
    }
    
    func canCompleteTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        if task.createdBy == currentUser.id { return true }
        if task.assignedTo == currentUser.id { return task.assigneeCanComplete }
        if let row = collaborators.first(where: { $0.taskId == task.id && $0.userId == currentUser.id }) {
            return row.canComplete
        }
        return false
    }
    
    func canManageTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return task.createdBy == currentUser.id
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
        if let row = collaborators.first(where: { $0.taskId == task.id && $0.userId == currentUser.id }) {
            return row.canLeave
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
                try await taskService.unassignTask(taskId: task.id)
                let update = FezerTaskUpdate(
                    taskId: task.id,
                    updatedBy: currentUser.id,
                    updateType: .assignment,
                    content: "\(getUserName(currentUser.id)) left the task"
                )
                let created = try await taskService.addTaskUpdate(update)
                taskUpdates.append(created)
            } else if let row = collaborators.first(where: { $0.userId == currentUser.id && $0.taskId == task.id }) {
                try await TaskShareService.shared.removeCollaborator(collaboratorId: row.id)
                let update = FezerTaskUpdate(
                    taskId: task.id,
                    updatedBy: currentUser.id,
                    updateType: .assignment,
                    content: "\(getUserName(currentUser.id)) left the task (collaborator)"
                )
                let created = try await taskService.addTaskUpdate(update)
                taskUpdates.append(created)
                await loadCollaborators(for: task)
            }
        } catch {
            handleError(error, context: "leaving task")
        }
    }
    
    // MARK: - Update Permissions
    func updatePermissions(for task: TaskDetailed, canEdit: Bool, canComplete: Bool, canLeave: Bool) async {
        do {
            try await taskService.updateTaskPermissions(
                taskId: task.id,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave
            )
        } catch {
            handleError(error, context: "updating permissions")
        }
    }

    /// Debounced persist for one `task_collaborators` row (Manage sheet collaborator toggles).
    func scheduleCollaboratorPermissionsSave(
        for task: TaskDetailed,
        collaboratorId: UUID,
        canEdit: Bool,
        canComplete: Bool,
        canLeave: Bool
    ) {
        pendingCollaboratorPermissionValues[collaboratorId] = CollaboratorPermissionState(
            canEdit: canEdit,
            canComplete: canComplete,
            canLeave: canLeave
        )
        pendingCollaboratorPermissionTasks[collaboratorId]?.cancel()
        pendingCollaboratorPermissionTasks[collaboratorId] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self else { return }
            await self.persistCollaboratorPermissions(
                for: task,
                collaboratorId: collaboratorId,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave
            )
        }
    }

    private func persistCollaboratorPermissions(
        for task: TaskDetailed,
        collaboratorId: UUID,
        canEdit: Bool,
        canComplete: Bool,
        canLeave: Bool
    ) async {
        do {
            try await TaskShareService.shared.updateCollaboratorPermissions(
                collaboratorId: collaboratorId,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave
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

        for task in pendingCollaboratorPermissionTasks.values {
            task.cancel()
        }
        pendingCollaboratorPermissionTasks.removeAll()

        for (collaboratorId, state) in pending {
            await persistCollaboratorPermissions(
                for: task,
                collaboratorId: collaboratorId,
                canEdit: state.canEdit,
                canComplete: state.canComplete,
                canLeave: state.canLeave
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
            let user = try await ProfileService.shared.fetchUserProfile(userId: userId)
            userCache[userId] = user
            return user
        } catch {
            print("TaskDetailViewModel: Failed to fetch user for id \(userId): \(error)")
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
        // Generate consistent initials based on UUID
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
        guard !newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let currentUser = authManager.currentUser else { return }
        
        isSubmittingComment = true
        
        var firstPhotoURL: String? = nil
        do {
            // Handle attachments upload (if any)
            if !attachments.isEmpty {
                for (_, attachment) in attachments.enumerated() {
                    let created = try await taskService.uploadTaskAttachment(
                        taskId: task.id,
                        fileData: attachment.data,
                        fileName: attachment.fileName,
                        fileType: attachment.fileType,
                        description: nil
                    )
                    if firstPhotoURL == nil && (created.fileType.lowercased().contains("image") || isImageType(created.fileType)) {
                        let publicURL = self.getAttachmentURL(created)
                        var bestURL: URL? = nil
                        if let pub = publicURL {
                            bestURL = pub
                        } else {
                            bestURL = await self.getSignedAttachmentURL(created)
                        }
                        if let url = bestURL {
                            firstPhotoURL = url.absoluteString
                        }
                    }
                    // Additional logic: could create .photo update for each attachment
                }
            }
        } catch {
            print("❌ TaskDetailViewModel: Error uploading attachment: \(error)")
            handleError(error, context: "uploading attachment")
        }
        
        let taskUpdate = FezerTaskUpdate(
            taskId: task.id,
            updatedBy: currentUser.id,
            updateType: .comment,
            content: newCommentText.trimmingCharacters(in: .whitespacesAndNewlines),
            oldValue: nil,
            newValue: nil,
            photoUrl: firstPhotoURL,
            hoursLogged: nil
        )
        
        do {
            let createdUpdate = try await taskService.addTaskUpdate(taskUpdate)
            
            // Append to the end so the newest appears closest to the input bar
            taskUpdates.append(createdUpdate)
            
            // Clear input & attachments
            newCommentText = ""
            clearAttachments()
            // Notify collaborators (best-effort, ignore errors)
            Task.detached { [taskService] in
                do {
                    let collaborators = try await TaskShareService.shared.fetchCollaboratorsForTask(taskId: task.id)
                    for collab in collaborators where collab.userId != currentUser.id {
                        let notif = Notification(
                            userId: collab.userId,
                            title: "New comment",
                            message: "\(await self.getUserName(currentUser.id)) commented on \(task.title)",
                            type: .taskComment,
                            relatedId: task.id.uuidString
                        )
                        _ = try? await NotificationService.shared.createNotification(notif)
                    }
                } catch {
                    // Silent failure; server may handle notifications separately
                    print("TaskDetailViewModel: notification fan-out failed: \(error)")
                }
            }
            
        } catch {
            print("❌ TaskDetailViewModel: Error adding comment: \(error)")
            handleError(error, context: "adding comment")
        }
        
        isSubmittingComment = false
    }

    // MARK: - Comment CRUD
    func updateComment(_ update: FezerTaskUpdate, newContent: String) async {
        guard update.updateType == .comment else { return }
        do {
            let updated = try await taskService.updateTaskUpdateContent(updateId: update.id, content: newContent)
            if let idx = taskUpdates.firstIndex(where: { $0.id == update.id }) {
                taskUpdates[idx] = updated
            }
        } catch {
            handleError(error, context: "updating comment")
        }
    }

    func deleteComment(_ update: FezerTaskUpdate) async {
        guard update.updateType == .comment else { return }
        do {
            try await taskService.deleteTaskUpdate(updateId: update.id)
            taskUpdates.removeAll { $0.id == update.id }
        } catch {
            handleError(error, context: "deleting comment")
        }
    }

    // MARK: - Pinning
    func togglePin(_ update: FezerTaskUpdate, for task: TaskDetailed) {
        if pinnedMessageIds.contains(update.id) {
            pinnedMessageIds.remove(update.id)
        } else {
            pinnedMessageIds.insert(update.id)
        }
        pinnedStore.savePins(Array(pinnedMessageIds), for: task.id)
    }

    func isPinned(_ id: UUID) -> Bool { pinnedMessageIds.contains(id) }
    
    func isCurrentUser(_ userId: UUID) -> Bool {
        return authManager.currentUser?.id == userId
    }
    
    func addAttachment(data: Data, fileName: String, fileType: String) {
        attachments.append(NewAttachment(data: data, fileName: fileName, fileType: fileType))
    }
    
    func clearAttachments() {
        attachments.removeAll()
    }
    
    // MARK: - Attachment Actions
    func downloadAttachment(_ attachment: TaskAttachment) {
        if let url = getAttachmentURL(attachment) {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
            return
        }
        Task { if let signed = await getSignedAttachmentURL(attachment) { DispatchQueue.main.async { UIApplication.shared.open(signed) } } }
    }

    func deleteAttachment(_ attachment: TaskAttachment, for task: TaskDetailed) async {
        do {
            try await taskService.deleteTaskAttachment(attachment)
            // Invalidate caches
            previewURLCache[attachment.filePath] = nil
            AttachmentPreviewCache.shared.remove(forFilePath: attachment.filePath)
            await loadTaskAttachments(for: task)
        } catch {
            handleError(error, context: "deleting attachment")
        }
    }

    func renameAttachment(_ attachment: TaskAttachment, newFileName: String, for task: TaskDetailed) async {
        do {
            let updated = try await taskService.updateTaskAttachmentMetadata(id: attachment.id, fileName: newFileName, description: attachment.description)
            // If file name changed, update local list without full reload for responsiveness
            if let idx = taskAttachments.firstIndex(where: { $0.id == updated.id }) {
                taskAttachments[idx].fileName = updated.fileName
            }
        } catch {
            handleError(error, context: "renaming attachment")
        }
    }
    
    /// Directly upload a file to the task and refresh the attachments list
    func uploadFileDirectly(to task: TaskDetailed, data: Data, fileName: String, fileType: String) async {
        isUploadingAttachment = true
        defer { isUploadingAttachment = false }
        do {
            let created = try await taskService.uploadTaskAttachment(
                taskId: task.id,
                fileData: data,
                fileName: fileName,
                fileType: fileType,
                description: nil
            )
            await loadTaskAttachments(for: task)
            uploadSuccessMessage = "Uploaded \(created.fileName)"
        } catch {
            print("❌ TaskDetailViewModel: Direct upload failed: \(error)")
            handleError(error, context: "uploading attachment")
        }
    }

    func getAttachmentURL(_ attachment: TaskAttachment) -> URL? {
        // Prefer SDK-generated public URL to avoid path mistakes; if bucket is private, this will still return a URL
        // but access may be restricted → we’ll fall back to a signed URL when needed.
        do {
            let url = try SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .getPublicURL(path: attachment.filePath)
            return url
        } catch {
            print("TaskDetailViewModel: getPublicURL failed: \(error)")
            return nil
        }
    }

    // Local helper for TaskDetailViewModel context
    private func isImageType(_ type: String) -> Bool {
        let t = type.lowercased()
        if t.contains("image/") { return true }
        return t.contains("jpeg") || t.contains("jpg") || t.contains("png") || t.contains("heic") || t.contains("heif") || t.contains("tiff") || t.contains("bmp") || t.contains("gif")
    }
    
    func getSignedAttachmentURL(_ attachment: TaskAttachment, expiresIn: Int = 3600) async -> URL? {
        do {
            let url = try await SupabaseService.shared.supabaseClient.storage
                .from("task-attachments")
                .createSignedURL(path: attachment.filePath, expiresIn: expiresIn)
            return url
        } catch {
            print("TaskDetailViewModel: createSignedURL failed: \(error)")
            return nil
        }
    }

    /// Prefer a signed URL for previews (works for both public and private buckets).
    /// Falls back to a public URL if signing fails.
    func getBestAttachmentURLForPreview(_ attachment: TaskAttachment) async -> URL? {
        if let cached = previewURLCache[attachment.filePath] {
            return cached
        }
        if let signed = await getSignedAttachmentURL(attachment) {
            previewURLCache[attachment.filePath] = signed
            return signed
        }
        let publicURL = getAttachmentURL(attachment)
        if let url = publicURL {
            previewURLCache[attachment.filePath] = url
        }
        return publicURL
    }

    // MARK: - Image transformation helpers (Supabase render endpoints)
    /// Build a Supabase render URL for a public image at a target width/height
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

    /// Build a Supabase render URL for a signed image using token at a target width/height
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

    /// Returns a transformed thumbnail URL (server-resized) if possible. Falls back to preview URL.
    func getThumbnailURL(for attachment: TaskAttachment, targetSize: CGSize) async -> URL? {
        guard isImageType(attachment.fileType) else { return await getBestAttachmentURLForPreview(attachment) }
        // Derive base from any storage URL without using await in an autoclosure
        let baseURL: URL?
        if let publicURL = getAttachmentURL(attachment) {
            baseURL = publicURL
        } else {
            baseURL = await getSignedAttachmentURL(attachment)
        }
        guard let baseURL = baseURL else { return nil }
        let scale = Int(UIScreen.main.scale)
        let maxDim = Int(max(targetSize.width, targetSize.height).rounded()) * max(1, scale)
        // Try signed token path first (works for private and public)
        if let signed = await getSignedAttachmentURL(attachment),
           let comps = URLComponents(url: signed, resolvingAgainstBaseURL: false),
           let token = comps.queryItems?.first(where: { $0.name == "token" })?.value,
           let render = buildSignedRenderURL(base: baseURL, token: token, width: maxDim, height: maxDim, quality: 65) {
            return render
        }
        // Fallback to public render path if available
        if let publicURL = getAttachmentURL(attachment) {
            // Extract the relative path after bucket name
            let bucket = "task-attachments"
            let path = attachment.filePath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? attachment.filePath
            if let render = buildPublicRenderURL(base: publicURL, bucket: bucket, path: path, width: maxDim, height: maxDim, quality: 65) {
                return render
            }
        }
        return await getBestAttachmentURLForPreview(attachment)
    }

    /// Returns a transformed image URL sized for the viewer. Falls back to best preview URL.
    func getSizedImageURL(for attachment: TaskAttachment, maxDimension: CGFloat, quality: Int = 80) async -> URL? {
        guard isImageType(attachment.fileType) else { return await getBestAttachmentURLForPreview(attachment) }
        let baseURL: URL?
        if let publicURL = getAttachmentURL(attachment) {
            baseURL = publicURL
        } else {
            baseURL = await getSignedAttachmentURL(attachment)
        }
        guard let baseURL = baseURL else { return nil }
        let dim = Int(maxDimension.rounded())
        if let signed = await getSignedAttachmentURL(attachment),
           let comps = URLComponents(url: signed, resolvingAgainstBaseURL: false),
           let token = comps.queryItems?.first(where: { $0.name == "token" })?.value,
           let render = buildSignedRenderURL(base: baseURL, token: token, width: dim, height: dim, quality: quality) {
            return render
        }
        if let publicURL = getAttachmentURL(attachment) {
            let bucket = "task-attachments"
            let path = attachment.filePath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? attachment.filePath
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
        progressSaveTask = Task { [weak self] in
            // debounce ~350ms
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self = self else { return }
            guard let currentUser = self.authManager.currentUser else { return }
			let update = FezerTaskUpdate(
                taskId: task.id,
                updatedBy: currentUser.id,
                updateType: .progress,
				content: "Progress updated to \(clamped)%",
                oldValue: nil,
                newValue: String(clamped),
                photoUrl: nil,
                hoursLogged: nil
            )
            do {
                try await self.taskService.setTaskProgress(taskId: task.id, percent: clamped)
                let created = try await self.taskService.addTaskUpdate(update)
                await MainActor.run {
                    self.taskUpdates.append(created)
                }
            } catch is CancellationError {
                // Ignore debounced cancellation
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
		progressSaveTask = Task { [weak self] in
			try? await Task.sleep(nanoseconds: 200_000_000)
			guard let self = self else { return }
			guard let currentUser = self.authManager.currentUser else { return }
			do {
				try await self.taskService.setTaskProgressAndHours(taskId: task.id, estimatedHours: total, actualHours: newActual, percent: percent)
				let actualStr = String(format: "%.2f", newActual)
				let totalStr = String(format: "%.2f", total)
				let contentText = "Progress updated to \(percent)% (\(actualStr)/\(totalStr))"
				let update = FezerTaskUpdate(
					taskId: task.id,
					updatedBy: currentUser.id,
					updateType: .progress,
					content: contentText,
					oldValue: nil,
					newValue: String(percent),
					photoUrl: nil,
					hoursLogged: nil
				)
				let created = try await self.taskService.addTaskUpdate(update)
				await MainActor.run {
					self.taskUpdates.append(created)
				}
			} catch is CancellationError {
				// ignore
			} catch {
				await MainActor.run { self.handleError(error, context: "saving progress") }
			}
		}
	}
}

// MARK: - Work Sessions
extension TaskDetailViewModel {

    var isTaskSessionActive: Bool { activeSessionStart != nil }

    var completedSessions: [FezerTaskUpdate] {
        taskUpdates.filter { $0.updateType == .workSession }
    }

    var sessionCount: Int {
        completedSessions.count + (isTaskSessionActive ? 1 : 0)
    }

    var totalTimeLogged: TimeInterval {
        completedSessions.compactMap { $0.hoursLogged }.reduce(0) { $0 + $1 * 3600 }
    }

    func startTaskSession(for task: TaskDetailed) async {
        let sessionNum = completedSessions.count + 1
        activeSessionStart = Date()
        activeSessionNumber = sessionNum
        saveActiveSession(taskId: task.id)

        if task.status == .upcoming {
            do { try await taskService.setTaskStatus(taskId: task.id, status: .active) } catch { }
        }
    }

    func endTaskSession(for task: TaskDetailed, comment: String?, photos: [UIImage]) async {
        guard let start = activeSessionStart else { return }
        guard let currentUser = authManager.currentUser else { return }

        let duration = Date().timeIntervalSince(start)
        let hours = duration / 3600

        let update = FezerTaskUpdate(
            taskId: task.id,
            updatedBy: currentUser.id,
            updateType: .workSession,
            content: comment?.trimmingCharacters(in: .whitespacesAndNewlines),
            hoursLogged: hours
        )

        do {
            let created = try await taskService.addTaskUpdate(update)
            taskUpdates.append(created)
        } catch {
            handleError(error, context: "recording work session")
        }

        for (i, photo) in photos.enumerated() {
            if let data = photo.jpegData(compressionQuality: 0.85) {
                let fileName = "session_\(activeSessionNumber)_\(i + 1).jpg"
                do {
                    _ = try await taskService.uploadTaskAttachment(
                        taskId: task.id,
                        fileData: data,
                        fileName: fileName,
                        fileType: "image/jpeg",
                        description: "Session \(activeSessionNumber) photo"
                    )
                } catch {
                    handleError(error, context: "uploading session photo")
                }
            }
        }

        let currentActual = task.actualHours ?? 0
        let newActual = currentActual + hours
        do {
            try await taskService.setTaskProgressAndHours(
                taskId: task.id,
                estimatedHours: task.estimatedHours ?? 0,
                actualHours: newActual,
                percent: progressPercent
            )
        } catch { }

        activeSessionStart = nil
        activeSessionNumber = 0
        clearActiveSession(taskId: task.id)
    }

    func loadSessionState(for taskId: UUID) {
        guard let data = UserDefaults.standard.dictionary(forKey: "fezer.session.\(taskId.uuidString)"),
              let startTimestamp = data["startedAt"] as? TimeInterval,
              let sessionNum = data["sessionNumber"] as? Int else {
            activeSessionStart = nil
            activeSessionNumber = 0
            return
        }
        activeSessionStart = Date(timeIntervalSince1970: startTimestamp)
        activeSessionNumber = sessionNum
    }

    func loadEndRequirements(for taskId: UUID) {
        requirePhotoOnEnd = UserDefaults.standard.bool(forKey: "fezer.endReq.photo.\(taskId.uuidString)")
        requireCommentOnEnd = UserDefaults.standard.bool(forKey: "fezer.endReq.comment.\(taskId.uuidString)")
    }

    func saveEndRequirements(for taskId: UUID) {
        UserDefaults.standard.set(requirePhotoOnEnd, forKey: "fezer.endReq.photo.\(taskId.uuidString)")
        UserDefaults.standard.set(requireCommentOnEnd, forKey: "fezer.endReq.comment.\(taskId.uuidString)")
    }

    private func saveActiveSession(taskId: UUID) {
        guard let start = activeSessionStart else { return }
        let data: [String: Any] = [
            "startedAt": start.timeIntervalSince1970,
            "sessionNumber": activeSessionNumber
        ]
        UserDefaults.standard.set(data, forKey: "fezer.session.\(taskId.uuidString)")
    }

    private func clearActiveSession(taskId: UUID) {
        UserDefaults.standard.removeObject(forKey: "fezer.session.\(taskId.uuidString)")
    }
}

// MARK: - Lightweight shared context
enum TaskDetailContext {
    static var currentTask: TaskDetailed = TaskDetailed(
        id: UUID(),
        title: "",
        description: nil,
        categoryId: nil,
        projectId: nil,
        parentTaskId: nil,
        priority: .medium,
        status: .upcoming,
        assignedTo: nil,
        createdBy: UUID(),
        dueDate: nil,
        completedAt: nil,
        estimatedHours: nil,
        actualHours: nil,
        progress: nil,
        location: nil,
        safetyRequirements: nil,
        materialsNeeded: nil,
        dependencies: nil,
        createdAt: Date(),
        updatedAt: nil,
        isActive: true,
        categoryName: nil,
        categoryColor: nil,
        categoryIcon: nil,
        projectName: nil,
        projectLocation: nil,
        assignedFullName: nil,
        creatorFullName: nil
    )
}

// MARK: - Pins storage using UserDefaults
final class PinnedMessagesStore {
    private let defaults = UserDefaults.standard
    private func key(_ taskId: UUID) -> String { "fezer.pins.\(taskId.uuidString)" }
    func loadPins(for taskId: UUID) -> Set<UUID> {
        if let arr = defaults.array(forKey: key(taskId)) as? [String] {
            return Set(arr.compactMap { UUID(uuidString: $0) })
        }
        return []
    }
    func savePins(_ pins: [UUID], for taskId: UUID) {
        let arr = pins.map { $0.uuidString }
        defaults.set(arr, forKey: key(taskId))
    }
}

// MARK: - AttachmentPreviewCache (inlined for target visibility)
final class AttachmentPreviewCache {
    static let shared = AttachmentPreviewCache()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let ioQueue = DispatchQueue(label: "fezer.attachmentPreviewCache.io", qos: .utility)
    private let fileManager = FileManager.default

    private init() {
        memoryCache.totalCostLimit = 64 * 1024 * 1024
    }

    func thumbnail(for attachment: TaskAttachment, previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        let key = cacheKey(filePath: attachment.filePath, size: targetSize)
        if let cached = memoryCache.object(forKey: key as NSString) { return cached }
        if let disk = loadFromDisk(key: key) {
            memoryCache.setObject(disk, forKey: key as NSString, cost: disk.diskCost)
            return disk
        }

        let result: UIImage?
        if attachment.fileType.lowercased().contains("pdf") {
            result = await generatePDFThumbnail(previewURL: previewURL, targetSize: targetSize)
        } else if attachment.fileType.lowercased().contains("image") || isPublicImageUTI(attachment.fileType) {
            result = await generateImageThumbnail(previewURL: previewURL, targetSize: targetSize)
        } else {
            result = nil
        }

        if let image = result {
            memoryCache.setObject(image, forKey: key as NSString, cost: image.diskCost)
            saveToDisk(image: image, key: key)
        }
        return result
    }

    func remove(forFilePath filePath: String) {
        let prefix = sanitized(filePath) + "_"
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let dir = self.cacheDirectory()
            if let files = try? self.fileManager.contentsOfDirectory(atPath: dir.path) {
                for name in files where name.hasPrefix(prefix) {
                    let url = dir.appendingPathComponent(name)
                    try? self.fileManager.removeItem(at: url)
                }
            }
        }
    }

    // MARK: - Image/PDF decoding
    private func generateImageThumbnail(previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        guard let url = previewURL else { return nil }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            if let src = CGImageSourceCreateWithData(data as CFData, nil) {
                let maxPixel = Int(max(targetSize.width, targetSize.height) * UIScreen.main.scale)
                let options: [NSString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let cgThumb = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
                    return UIImage(cgImage: cgThumb)
                }
            }
            return UIImage(data: data)
        } catch { return nil }
    }

    private func generatePDFThumbnail(previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        guard let url = previewURL else { return nil }
        if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
            let scale = UIScreen.main.scale
            let size = CGSize(width: targetSize.width * scale, height: targetSize.height * scale)
            return page.thumbnail(of: size, for: .mediaBox)
        }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            if let doc = PDFDocument(data: data), let page = doc.page(at: 0) {
                let scale = UIScreen.main.scale
                let size = CGSize(width: targetSize.width * scale, height: targetSize.height * scale)
                return page.thumbnail(of: size, for: .mediaBox)
            }
        } catch { }
        return nil
    }

    // MARK: - Helpers
    private func isPublicImageUTI(_ type: String) -> Bool {
        let t = type.lowercased()
        return t.contains("public.jpeg") || t.contains("public.png") || t.contains("public.heic") || t.contains("public.heif") || t.contains("public.tiff") || t.contains("com.microsoft.bmp") || t.contains("com.compuserve.gif")
    }

    private func cacheKey(filePath: String, size: CGSize) -> String {
        let base = sanitized(filePath)
        let w = Int(size.width.rounded())
        let h = Int(size.height.rounded())
        return "\(base)_\(w)x\(h)"
    }

    private func sanitized(_ path: String) -> String {
        path.replacingOccurrences(of: "/", with: "_")
    }

    private func cacheDirectory() -> URL {
        let urls = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        let dir = urls[0].appendingPathComponent("AttachmentPreviews", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func loadFromDisk(key: String) -> UIImage? {
        let url = cacheDirectory().appendingPathComponent(key + ".jpg")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    private func saveToDisk(image: UIImage, key: String) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let url = self.cacheDirectory().appendingPathComponent(key + ".jpg")
            if let data = image.jpegData(compressionQuality: 0.85) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}

private extension UIImage {
    var diskCost: Int { Int(size.width * size.height * scale * scale) }
}
