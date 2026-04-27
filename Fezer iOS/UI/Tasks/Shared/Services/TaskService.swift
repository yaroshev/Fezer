import Foundation
import Supabase

// MARK: - Task Service (V2 — routes through Store)
class TaskService: ObservableObject {
    static let shared = TaskService()

    private let store = Store.shared

    private init() {}

    // MARK: - Task Categories

    func fetchTaskCategories() async throws -> [TaskCategory] {
        let objs = try await store.taskCategories()
        return objs.map { $0.asTaskCategory() }
    }

    func createTaskCategory(_ category: TaskCategory) async throws -> TaskCategory {
        let orgId = try await store.ensurePersonalOrgId()
        let obj = Obj.taskCategory(
            id: category.id,
            name: category.name,
            orgId: orgId,
            description: category.description,
            color: category.color,
            icon: category.icon
        )
        try await store.insert(obj)
        return category
    }

    // MARK: - Tasks

    func fetchTasks(
        projectId: UUID? = nil,
        assignedTo: UUID? = nil,
        status: FezerTaskStatus? = nil,
        priority: FezerTaskPriority? = nil,
        categoryId: UUID? = nil,
        includeCompleted: Bool = true
    ) async throws -> [TaskDetailed] {
        var tasks = try await store.objects(type: .task, excludeArchived: true, limit: 500)
            .map { $0.asTaskDetailed() }
        if let p = projectId { tasks = tasks.filter { $0.projectId == p } }
        if let a = assignedTo { tasks = tasks.filter { $0.assignedTo == a } }
        if let s = status { tasks = tasks.filter { $0.status == s } }
        if let pr = priority { tasks = tasks.filter { $0.priority == pr } }
        if let c = categoryId { tasks = tasks.filter { $0.categoryId == c } }
        if !includeCompleted { tasks = tasks.filter { $0.status != .completed } }
        return tasks.sorted { lhs, rhs in
            if lhs.priority != rhs.priority { return lhs.priority.sortOrder > rhs.priority.sortOrder }
            let lDue = lhs.dueDate ?? .distantFuture
            let rDue = rhs.dueDate ?? .distantFuture
            if lDue != rDue { return lDue < rDue }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func fetchVisibleTasks(
        for userId: UUID,
        projectId: UUID? = nil,
        status: FezerTaskStatus? = nil,
        priority: FezerTaskPriority? = nil,
        categoryId: UUID? = nil,
        includeCompleted: Bool = true
    ) async throws -> [TaskDetailed] {
        var tasks = try await store.visibleTasks(
            userId: userId,
            includeCompleted: includeCompleted
        ).map { $0.asTaskDetailed() }
        if let p = projectId { tasks = tasks.filter { $0.projectId == p } }
        if let s = status { tasks = tasks.filter { $0.status == s } }
        if let pr = priority { tasks = tasks.filter { $0.priority == pr } }
        if let c = categoryId { tasks = tasks.filter { $0.categoryId == c } }
        return tasks.sorted { lhs, rhs in
            if lhs.priority != rhs.priority { return lhs.priority.sortOrder > rhs.priority.sortOrder }
            let lDue = lhs.dueDate ?? .distantFuture
            let rDue = rhs.dueDate ?? .distantFuture
            if lDue != rDue { return lDue < rDue }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func fetchTask(id: UUID) async throws -> TaskDetailed {
        guard let obj = try await store.object(id: id) else {
            throw TaskError.unauthorized
        }
        return obj.asTaskDetailed()
    }

    func createTask(_ task: FezerTask) async throws -> FezerTask {
        let orgId: UUID
        if let cid = task.companyId {
            orgId = cid
        } else {
            orgId = try await store.ensurePersonalOrgId()
        }
        let created = try await store.createTask(
            title: task.title,
            orgId: orgId,
            description: task.description,
            priority: task.priority,
            status: V2ObjectStatus(rawValue: task.status.rawValue) ?? .upcoming,
            assignedTo: task.assignedTo,
            projectId: task.projectId,
            categoryId: task.categoryId,
            parentTaskId: task.parentTaskId,
            dueDate: task.dueDate,
            startDate: task.startDate,
            locationId: task.locationId,
            estimatedHours: task.estimatedHours,
            safetyRequirements: task.safetyRequirements,
            materialsNeeded: task.materialsNeeded,
            instructions: task.instructions,
            dependencies: task.dependencies,
            assigneeCanEdit: task.assigneeCanEdit,
            assigneeCanComplete: task.assigneeCanComplete,
            assigneeCanLeave: task.assigneeCanLeave,
            assigneeCanInvite: task.assigneeCanInvite,
            createdBy: task.createdBy
        )
        return created.asFezerTask()
    }

    func updateTask(_ task: FezerTask) async throws -> FezerTask {
        guard var obj = try await store.object(id: task.id) else {
            throw TaskError.invalidData
        }
        obj.name = task.title
        obj.taskDescription = task.description
        obj.categoryId = task.categoryId
        obj.projectId = task.projectId
        obj.parentTaskId = task.parentTaskId
        obj.priority = task.priority.rawValue
        obj.status = task.status.rawValue
        obj.assignedTo = task.assignedTo
        obj.startDate = task.startDate
        obj.dueDate = task.dueDate
        obj.completedAt = task.completedAt
        obj.estimatedHours = task.estimatedHours
        obj.actualHours = task.actualHours
        obj.progress = task.progress
        obj.safetyRequirements = task.safetyRequirements
        obj.materialsNeeded = task.materialsNeeded
        obj.dependencies = task.dependencies
        obj.instructions = task.instructions
        obj.locationId = task.locationId
        obj.assigneeCanEdit = task.assigneeCanEdit
        obj.assigneeCanComplete = task.assigneeCanComplete
        obj.assigneeCanLeave = task.assigneeCanLeave
        obj.assigneeCanInvite = task.assigneeCanInvite
        obj.updatedAt = .now
        try await store.update(obj)
        return task
    }

    func deleteTask(id: UUID) async throws {
        try await store.deleteTask(id)
    }

    func assignTask(taskId: UUID, to userId: UUID) async throws {
        guard let actor = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        try await store.assignTask(taskId, to: userId, by: actor.id)
    }

    func unassignTask(taskId: UUID) async throws {
        guard let actor = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        try await store.unassignTask(taskId, by: actor.id)
    }

    func updateTaskPermissions(taskId: UUID, canEdit: Bool, canComplete: Bool, canLeave: Bool, canInvite: Bool) async throws {
        guard var obj = try await store.object(id: taskId) else { return }
        obj.assigneeCanEdit = canEdit
        obj.assigneeCanComplete = canComplete
        obj.assigneeCanLeave = canLeave
        obj.assigneeCanInvite = canInvite
        obj.updatedAt = .now
        try await store.update(obj)
    }

    func completeTask(id: UUID, hoursLogged: Double? = nil) async throws {
        guard let actor = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        try await store.completeTask(id, by: actor.id, hoursLogged: hoursLogged)
    }

    // MARK: - Task Updates (Events)

    func fetchTaskUpdates(for taskId: UUID) async throws -> [FezerTaskUpdate] {
        let events = try await store.events(objectId: taskId, limit: 500)
        return events.compactMap { $0.asFezerTaskUpdate() }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func addTaskUpdate(_ update: FezerTaskUpdate) async throws -> FezerTaskUpdate {
        guard let task = try await store.object(id: update.taskId) else {
            throw TaskError.invalidData
        }
        let eventType: V2EventType = {
            switch update.updateType {
            case .comment:      return .comment
            case .statusChange: return .statusChange
            case .assignment:   return .assignment
            case .completion:   return .completion
            case .progress:     return .hoursLogged
            case .photo:        return .photoAdded
            case .issue:        return .comment
            case .workSession:  return .hoursLogged
            }
        }()
        let evt = Evt(
            id: update.id,
            objectId: update.taskId,
            orgId: task.orgId,
            type: eventType,
            actorId: update.updatedBy,
            payload: [
                "content": .from(update.content),
                "old_value": .from(update.oldValue),
                "new_value": .from(update.newValue),
                "photo_url": .from(update.photoUrl),
                "hours_logged": .from(update.hoursLogged),
                "update_type": .string(update.updateType.rawValue),
            ].compact
        )
        try await store.insert(evt)
        return update
    }

    func updateTaskUpdateContent(updateId: UUID, content: String) async throws -> FezerTaskUpdate {
        try await store.editTaskComment(eventId: updateId, newText: content)
        let events = try await store.events(objectId: UUID(), limit: 1)
        _ = events
        return FezerTaskUpdate(
            id: updateId, taskId: UUID(), updatedBy: UUID(),
            updateType: .comment, content: content
        )
    }

    func deleteTaskUpdate(updateId: UUID) async throws {
        try await store.deleteTaskComment(eventId: updateId)
    }

    func addProgressUpdate(taskId: UUID, percent: Int, updatedBy: UUID) async throws -> FezerTaskUpdate {
        let clamped = max(0, min(100, percent))
        let update = FezerTaskUpdate(
            taskId: taskId, updatedBy: updatedBy,
            updateType: .progress, newValue: String(clamped)
        )
        return try await addTaskUpdate(update)
    }

    // MARK: - Quick setters

    func setTaskStatus(taskId: UUID, status: FezerTaskStatus) async throws {
        guard let actor = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        let v2 = V2ObjectStatus(rawValue: status.rawValue) ?? .upcoming
        try await store.setTaskStatus(taskId, status: v2, by: actor.id)
    }

    func setTaskPriority(taskId: UUID, priority: FezerTaskPriority) async throws {
        guard var obj = try await store.object(id: taskId) else { return }
        obj.priority = priority.rawValue
        obj.updatedAt = .now
        try await store.update(obj)
    }

    func setTaskProject(taskId: UUID, projectId: UUID?) async throws {
        guard var obj = try await store.object(id: taskId) else { return }
        obj.projectId = projectId
        obj.updatedAt = .now
        try await store.update(obj)
    }

    func setTaskProgress(taskId: UUID, percent: Int) async throws {
        let clamped = max(0, min(100, percent))
        try await store.setTaskProgress(taskId, percent: Double(clamped), estimatedHours: nil, actualHours: nil)
    }

    func setTaskProgressAndHours(taskId: UUID, estimatedHours: Double?, actualHours: Double?, percent: Int) async throws {
        let clamped = max(0, min(100, percent))
        try await store.setTaskProgress(taskId, percent: Double(clamped), estimatedHours: estimatedHours, actualHours: actualHours)
    }

    // MARK: - Task Statistics

    func getTaskStatistics(for projectId: UUID? = nil) async throws -> TaskStatistics {
        let stats = try await TaskEngine.statistics(createdBy: nil, projectId: projectId)
        return TaskStatistics(
            projectId: projectId,
            totalTasks: stats.total,
            completedTasks: stats.completed,
            activeTasks: stats.active,
            upcomingTasks: stats.upcoming,
            overdueTasks: stats.overdue,
            urgentTasks: stats.urgent
        )
    }

    // MARK: - Convenience fetchers

    func getMyTasks(userId: UUID, includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        try await fetchVisibleTasks(for: userId, includeCompleted: includeCompleted)
    }

    func getTasksCreatedBy(userId: UUID, includeCompleted: Bool = true) async throws -> [TaskDetailed] {
        var tasks = try await store.visibleTasks(userId: userId, includeCompleted: includeCompleted)
            .filter { $0.createdBy == userId }
            .map { $0.asTaskDetailed() }
        if !includeCompleted { tasks = tasks.filter { $0.status != .completed } }
        return tasks
    }

    func getAllActiveTasks(includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        try await fetchTasks(includeCompleted: includeCompleted)
    }

    func getMyAvailableTasks(userId: UUID, includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        var tasks = try await store.objects(type: .task, excludeArchived: true, limit: 500)
            .map { $0.asTaskDetailed() }
        tasks = tasks.filter { $0.assignedTo == userId || $0.assignedTo == nil }
        if !includeCompleted { tasks = tasks.filter { $0.status != .completed } }
        return tasks
    }

    func getOverdueTasks(projectId: UUID? = nil) async throws -> [TaskDetailed] {
        let uid = await AuthManager.shared.currentUser?.id
        var tasks = try await store.overdueTasks(mergeSharedWithUserId: uid).map { $0.asTaskDetailed() }
        if let p = projectId { tasks = tasks.filter { $0.projectId == p } }
        return tasks
    }

    func getUrgentTasks(projectId: UUID? = nil) async throws -> [TaskDetailed] {
        let uid = await AuthManager.shared.currentUser?.id
        var tasks = try await store.urgentTasks(mergeSharedWithUserId: uid).map { $0.asTaskDetailed() }
        if let p = projectId { tasks = tasks.filter { $0.projectId == p } }
        return tasks
    }

    func fetchTasksAssignedToUsers(_ userIds: [UUID], includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        guard !userIds.isEmpty else { return [] }
        let idSet = Set(userIds)
        var tasks = try await store.objects(type: .task, excludeArchived: true, limit: 500)
            .filter { obj in
                guard let assigned = obj.assignedTo else { return false }
                return idSet.contains(assigned)
            }
            .map { $0.asTaskDetailed() }
        if !includeCompleted { tasks = tasks.filter { $0.status != .completed } }
        return tasks
    }

    func getTasksByStatus(_ status: FezerTaskStatus, projectId: UUID? = nil) async throws -> [TaskDetailed] {
        try await fetchTasks(projectId: projectId, status: status)
    }

    func getTasksForUser(userId: UUID, projectId: UUID) async throws -> [TaskDetailed] {
        try await fetchTasks(projectId: projectId, assignedTo: userId, includeCompleted: true)
    }

    func getTasksForUserAllProjects(userId: UUID, includeCompleted: Bool = true) async throws -> [TaskDetailed] {
        try await fetchTasks(assignedTo: userId, includeCompleted: includeCompleted)
    }

    // MARK: - Sub-tasks

    func fetchChildTasks(parentId: UUID) async throws -> [TaskDetailed] {
        try await store.childTasks(parentId: parentId, includeCompleted: true)
            .map { $0.asTaskDetailed() }
    }

    func fetchChildTaskProgress(parentId: UUID) async throws -> (completed: Int, total: Int) {
        let children = try await store.childTasks(parentId: parentId, includeCompleted: true)
        let completed = children.filter { $0.status == V2ObjectStatus.completed.rawValue }.count
        return (completed, children.count)
    }

    // MARK: - Task Checklist Items

    func fetchChecklistItems(for taskId: UUID) async throws -> [TaskChecklistItem] {
        let items = try await store.checklists(taskId: taskId)
        return items.enumerated().map { (idx, obj) in
            TaskChecklistItem(
                id: obj.id,
                taskId: taskId,
                itemText: obj.itemText ?? obj.name,
                isCompleted: obj.isCompleted,
                completedBy: obj.completedBy,
                completedAt: obj.completedAt,
                assignedTo: obj.assignedTo,
                sortOrder: obj.sortOrder ?? idx,
                comment: obj.notes,
                createdAt: obj.createdAt
            )
        }.sorted { $0.sortOrder < $1.sortOrder }
    }

    func addChecklistItem(_ item: TaskChecklistItem) async throws -> TaskChecklistItem {
        guard let task = try await store.object(id: item.taskId) else {
            throw TaskError.invalidData
        }
        let created = try await store.addChecklistItem(
            taskId: item.taskId,
            text: item.itemText,
            orgId: task.orgId,
            sortOrder: item.sortOrder,
            by: item.completedBy ?? task.createdBy ?? UUID()
        )
        return TaskChecklistItem(
            id: created.id,
            taskId: item.taskId,
            itemText: created.itemText ?? created.name,
            isCompleted: false,
            sortOrder: item.sortOrder,
            createdAt: created.createdAt
        )
    }

    func addChecklistItems(_ items: [TaskChecklistItem]) async throws -> [TaskChecklistItem] {
        var results: [TaskChecklistItem] = []
        for item in items {
            let created = try await addChecklistItem(item)
            results.append(created)
        }
        return results
    }

    func toggleChecklistItem(_ item: TaskChecklistItem, completedBy: UUID) async throws -> TaskChecklistItem {
        try await store.toggleChecklistItem(item.id, by: completedBy)
        guard let updated = try await store.object(id: item.id) else {
            throw TaskError.invalidData
        }
        return TaskChecklistItem(
            id: updated.id,
            taskId: item.taskId,
            itemText: updated.itemText ?? updated.name,
            isCompleted: updated.isCompleted,
            completedBy: updated.completedBy,
            completedAt: updated.completedAt,
            assignedTo: updated.assignedTo,
            sortOrder: updated.sortOrder ?? item.sortOrder,
            comment: updated.notes,
            createdAt: updated.createdAt
        )
    }

    func updateChecklistItem(_ item: TaskChecklistItem, itemText: String) async throws -> TaskChecklistItem {
        try await store.updateChecklistItemText(item.id, text: itemText)
        var copy = item
        copy.itemText = itemText
        return copy
    }

    func assignChecklistItem(_ item: TaskChecklistItem, to userId: UUID?) async throws -> TaskChecklistItem {
        try await store.assignChecklistItem(item.id, to: userId)
        var copy = item
        copy.assignedTo = userId
        return copy
    }

    func updateChecklistItemComment(_ item: TaskChecklistItem, comment: String?) async throws -> TaskChecklistItem {
        guard var obj = try await store.object(id: item.id) else {
            throw TaskError.invalidData
        }
        obj.notes = comment
        obj.updatedAt = .now
        try await store.update(obj)
        var copy = item
        copy.comment = comment
        return copy
    }

    func deleteChecklistItem(_ item: TaskChecklistItem) async throws {
        try await store.deleteChecklistItem(item.id)
    }

    func deleteChecklistItems(ids: [UUID]) async throws {
        for id in ids { try await store.deleteChecklistItem(id) }
    }

    func setChecklistItemsCompletion(ids: [UUID], completed: Bool, completedBy: UUID) async throws {
        for id in ids {
            guard var obj = try await store.object(id: id) else { continue }
            obj.isCompleted = completed
            obj.completedBy = completed ? completedBy : nil
            obj.completedAt = completed ? .now : nil
            obj.updatedAt = .now
            try await store.update(obj)
        }
    }

    // MARK: - Checklist Item Attachments

    func fetchChecklistItemAttachments(for checklistItemId: UUID) async throws -> [TaskChecklistItemAttachment] {
        let objs = try await store.objectsVia(predicate: .attachedTo, targetId: checklistItemId, type: .attachment)
        return objs.map { $0.asChecklistItemAttachment(checklistItemId: checklistItemId) }
    }

    func uploadChecklistItemAttachment(
        checklistItemId: UUID,
        fileData: Data,
        fileName: String,
        fileType: String
    ) async throws -> TaskChecklistItemAttachment {
        guard let session = try? await SupabaseService.shared.getCurrentSession(),
              let authUserId = UUID(uuidString: session.user.id.uuidString) else {
            throw TaskError.unauthorized
        }
        let safe = fileName.replacingOccurrences(of: "/", with: "_")
        let unique = "\(UUID().uuidString)_\(safe)"
        let path = "task_checklist_items/\(checklistItemId.uuidString)/\(unique)"
        try await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .upload(path, data: fileData, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                upsert: false
            ))

        guard let parent = try await store.object(id: checklistItemId) else {
            throw TaskError.invalidData
        }
        let att = try await store.addTaskAttachment(
            taskId: checklistItemId,
            name: safe, filePath: path,
            fileName: safe, fileType: fileType,
            fileSize: fileData.count,
            orgId: parent.orgId, by: authUserId
        )
        return att.asChecklistItemAttachment(checklistItemId: checklistItemId)
    }

    func deleteChecklistItemAttachment(_ attachment: TaskChecklistItemAttachment) async throws {
        _ = try? await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .remove(paths: [attachment.filePath])
        try await store.deleteTaskAttachment(attachment.id)
    }

    // MARK: - Task Attachments

    /// Uploads to the `task-attachments` bucket **without** inserting `api.object` / `api.relationship` rows.
    ///
    /// Work-session and other flows attach the returned storage path on **events** (`photo_url` in payload).
    /// Creating a separate attachment object can fail RLS for assignees/collaborators who may update the task
    /// but are not allowed to insert secondary `object` rows in some policies.
    func uploadTaskAttachmentStorageOnly(
        taskId: UUID,
        fileData: Data,
        fileName: String
    ) async throws -> (path: String, sanitizedFileName: String) {
        guard (try? await SupabaseService.shared.getCurrentSession()) != nil else {
            throw TaskError.unauthorized
        }
        let safe = fileName.replacingOccurrences(of: "/", with: "_")
        let unique = "\(UUID().uuidString)_\(safe)"
        let path = "tasks/\(taskId.uuidString)/\(unique)"
        try await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .upload(path, data: fileData, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                upsert: false
            ))
        return (path, safe)
    }

    func uploadTaskAttachment(
        taskId: UUID,
        fileData: Data,
        fileName: String,
        fileType: String,
        description: String? = nil
    ) async throws -> TaskAttachment {
        guard let session = try? await SupabaseService.shared.getCurrentSession(),
              let authUserId = UUID(uuidString: session.user.id.uuidString) else {
            throw TaskError.unauthorized
        }
        let (path, safe) = try await uploadTaskAttachmentStorageOnly(
            taskId: taskId,
            fileData: fileData,
            fileName: fileName
        )

        guard let task = try await store.object(id: taskId) else {
            throw TaskError.invalidData
        }
        let att = try await store.addTaskAttachment(
            taskId: taskId,
            name: safe, filePath: path,
            fileName: safe, fileType: fileType,
            fileSize: fileData.count,
            orgId: task.orgId,
            by: authUserId
        )
        return TaskAttachment(
            id: att.id, taskId: taskId,
            fileName: safe, filePath: path,
            fileType: fileType, fileSize: Int64(fileData.count),
            uploadedBy: authUserId, description: description,
            createdAt: att.createdAt
        )
    }

    func fetchTaskAttachments(for taskId: UUID) async throws -> [TaskAttachment] {
        let objs = try await store.taskAttachments(taskId: taskId)
        return objs.map { obj in
            TaskAttachment(
                id: obj.id, taskId: taskId,
                fileName: obj.fileName ?? obj.name,
                filePath: obj.filePath ?? "",
                fileType: obj.fileType ?? "application/octet-stream",
                fileSize: Int64(obj.fileSize ?? 0),
                uploadedBy: obj.createdBy ?? UUID(),
                createdAt: obj.createdAt
            )
        }
    }

    struct TaskAttachmentUpdate: Codable {
        let file_name: String?
        let description: String?
        let updated_at: String
        init(fileName: String? = nil, description: String? = nil) {
            self.file_name = fileName
            self.description = description
            self.updated_at = ISO8601DateFormatter().string(from: Date())
        }
    }

    func updateTaskAttachmentMetadata(id: UUID, fileName: String? = nil, description: String? = nil) async throws -> TaskAttachment {
        guard var obj = try await store.object(id: id) else { throw TaskError.invalidData }
        if let fn = fileName { obj.fileName = fn; obj.name = fn }
        if let d = description { obj.notes = d }
        obj.updatedAt = .now
        try await store.update(obj)
        return TaskAttachment(
            id: obj.id, taskId: UUID(),
            fileName: obj.fileName ?? obj.name,
            filePath: obj.filePath ?? "",
            fileType: obj.fileType ?? "",
            fileSize: Int64(obj.fileSize ?? 0),
            uploadedBy: obj.createdBy ?? UUID(),
            description: obj.notes,
            createdAt: obj.createdAt
        )
    }

    func deleteTaskAttachment(_ attachment: TaskAttachment) async throws {
        _ = try? await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .remove(paths: [attachment.filePath])
        try await store.deleteTaskAttachment(attachment.id)
    }

    // MARK: - In-app notifications (legacy passthrough)

    func fetchUnreadNotifications(for userId: UUID) async throws -> [Notification] {
        let supabase = SupabaseService.shared.supabaseClient.schema("api")
        let response = try await supabase
            .from("notifications")
            .select()
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
            .order("created_at", ascending: false)
            .execute()
        let rows = try JSONDecoder().decode([NotificationResponse].self, from: response.data)
        return rows.compactMap { $0.toNotification() }
    }

    func markTaskNotificationsAsRead(taskId: UUID, for userId: UUID) async throws {
        let supabase = SupabaseService.shared.supabaseClient.schema("api")
        let patch = NotificationUpdate(isRead: true)
        let _ = try await supabase
            .from("notifications")
            .update(patch)
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
            .or("related_id.eq.\(taskId.uuidString),data->>task_id.eq.\(taskId.uuidString)")
            .or(
                NotificationType.taskActionLifecycleTypes
                    .map { "type.eq.\($0.rawValue)" }
                    .joined(separator: ",")
            )
            .execute()
    }
}


// MARK: - Obj ↔ UI model converters

extension Obj {
    func asTaskDetailed() -> TaskDetailed {
        return TaskDetailed(
            id: id, title: name,
            description: taskDescription,
            categoryId: categoryId,
            projectId: projectId,
            parentTaskId: parentTaskId,
            companyId: companyId,
            locationId: locationId,
            priority: taskPriority,
            status: taskStatus,
            assignedTo: assignedTo,
            createdBy: createdBy ?? UUID(),
            startDate: startDate,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: estimatedHours,
            actualHours: actualHours,
            progress: progress,
            location: nil,
            safetyRequirements: safetyRequirements,
            materialsNeeded: materialsNeeded,
            dependencies: dependencies,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isActive: true,
            categoryName: categoryName,
            categoryColor: categoryColor,
            categoryIcon: categoryIcon,
            projectName: projectName,
            projectLocation: projectLocation,
            assignedFullName: assignedFullName,
            creatorFullName: creatorFullName,
            companyName: companyName,
            locationName: locationName,
            locationCode: locationCode,
            locationTypeName: locationTypeName,
            locationPath: locationPath,
            assigneeCanEdit: assigneeCanEdit,
            assigneeCanComplete: assigneeCanComplete,
            assigneeCanLeave: assigneeCanLeave,
            assigneeCanInvite: assigneeCanInvite
        )
    }

    func asFezerTask() -> FezerTask {
        FezerTask(
            id: id, title: name,
            description: taskDescription,
            categoryId: categoryId,
            projectId: projectId,
            parentTaskId: parentTaskId,
            companyId: companyId,
            locationId: locationId,
            priority: taskPriority,
            status: taskStatus,
            assignedTo: assignedTo,
            assignedTeams: [],
            createdBy: createdBy ?? UUID(),
            startDate: startDate,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: estimatedHours,
            actualHours: actualHours,
            progress: progress,
            safetyRequirements: safetyRequirements,
            materialsNeeded: materialsNeeded,
            dependencies: dependencies,
            instructions: instructions,
            templateId: templateId,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isActive: status != V2ObjectStatus.archived.rawValue,
            assigneeCanEdit: assigneeCanEdit,
            assigneeCanComplete: assigneeCanComplete,
            assigneeCanLeave: assigneeCanLeave,
            assigneeCanInvite: assigneeCanInvite
        )
    }

    func asTaskCategory() -> TaskCategory {
        TaskCategory(
            id: id, name: name,
            description: notes,
            color: color ?? "blue",
            icon: icon ?? "list.bullet",
            isActive: true,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    fileprivate func asChecklistItemAttachment(checklistItemId: UUID) -> TaskChecklistItemAttachment {
        TaskChecklistItemAttachment(
            id: id, checklistItemId: checklistItemId,
            fileName: fileName ?? name,
            filePath: filePath ?? "",
            fileType: fileType ?? "application/octet-stream",
            fileSize: Int64(fileSize ?? 0),
            uploadedBy: createdBy,
            createdAt: createdAt
        )
    }
}

extension EventRecord {
    func asFezerTaskUpdate() -> FezerTaskUpdate? {
        guard let display = updateDisplay else { return nil }
        return FezerTaskUpdate(
            id: id, taskId: objectId,
            updatedBy: actorId ?? UUID(),
            updateType: display,
            content: content,
            oldValue: oldValue,
            newValue: newValue,
            photoUrl: photoUrl,
            hoursLogged: hoursLoggedValue,
            createdAt: occurredAt
        )
    }
}
