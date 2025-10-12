import Foundation
import Supabase

// MARK: - Task Service
class TaskService: ObservableObject {
    static let shared = TaskService()
    
    // Use the "api" schema – all task-related tables live there (tasks, task_updates, etc.)
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    private let iso8601Formatter = ISO8601DateFormatter()
    
    private init() {}
    
    // MARK: - Task Categories
    
    /// Fetch all task categories
    func fetchTaskCategories() async throws -> [TaskCategory] {
        print("TaskService: Fetching task categories")
        
        do {
            let response = try await supabase
                .from("task_categories")
                .select("*")
                .eq("is_active", value: true)
                .order("name", ascending: true)
                .execute()
            
            let categoryResponses = try JSONDecoder().decode([TaskCategoryResponse].self, from: response.data)
            let categories = categoryResponses.compactMap { TaskCategory.fromResponse($0) }
            
            print("✅ TaskService: Fetched \(categories.count) task categories")
            return categories
            
        } catch {
            print("❌ TaskService: Error fetching task categories: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Create a new task category
    func createTaskCategory(_ category: TaskCategory) async throws -> TaskCategory {
        print("TaskService: Creating task category: \(category.name)")
        
        do {
            let categoryInsert = TaskCategoryInsert(from: category)
            
            let response = try await supabase
                .from("task_categories")
                .insert(categoryInsert)
                .select()
                .single()
                .execute()
            
            let categoryResponse = try JSONDecoder().decode(TaskCategoryResponse.self, from: response.data)
            
            guard let createdCategory = TaskCategory.fromResponse(categoryResponse) else {
                throw TaskError.invalidData
            }
            
            print("✅ TaskService: Created task category successfully")
            return createdCategory
            
        } catch {
            print("❌ TaskService: Error creating task category: \(error)")
            throw TaskError.createFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Tasks
    
    /// Fetch all tasks with filters
    func fetchTasks(
        projectId: UUID? = nil,
        assignedTo: UUID? = nil,
        status: FezerTaskStatus? = nil,
        priority: FezerTaskPriority? = nil,
        categoryId: UUID? = nil,
        includeCompleted: Bool = true
    ) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks with filters")
        
        do {
            var queryBuilder = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
            
            // Apply filters
            if let projectId = projectId {
                queryBuilder = queryBuilder.eq("project_id", value: projectId.uuidString)
            }
            
            if let assignedTo = assignedTo {
                queryBuilder = queryBuilder.eq("assigned_to", value: assignedTo.uuidString)
            }
            
            if let status = status {
                queryBuilder = queryBuilder.eq("status", value: status.rawValue)
            }
            
            if let priority = priority {
                queryBuilder = queryBuilder.eq("priority", value: priority.rawValue)
            }
            
            if let categoryId = categoryId {
                queryBuilder = queryBuilder.eq("category_id", value: categoryId.uuidString)
            }
            
            if !includeCompleted {
                queryBuilder = queryBuilder.neq("status", value: FezerTaskStatus.completed.rawValue)
            }
            
            // Order by priority (urgent first) and due date
            let response = try await queryBuilder
                .order("priority", ascending: false)
                .order("due_date", ascending: true)
                .order("created_at", ascending: false)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { TaskDetailed.fromResponse($0) }
            
            print("✅ TaskService: Fetched \(tasks.count) tasks")
            return tasks
            
        } catch {
            print("❌ TaskService: Error fetching tasks: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch a single task by ID
    func fetchTask(id: UUID) async throws -> TaskDetailed {
        print("TaskService: Fetching task: \(id)")
        
        do {
            let response = try await supabase
                .from("tasks_detailed")
                .select("*")
                .eq("id", value: id.uuidString)
                .single()
                .execute()
            
            let taskResponse = try JSONDecoder().decode(TaskDetailedResponse.self, from: response.data)
            
            guard let task = TaskDetailed.fromResponse(taskResponse) else {
                throw TaskError.invalidData
            }
            
            print("✅ TaskService: Fetched task successfully")
            return task
            
        } catch {
            print("❌ TaskService: Error fetching task: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Create a new task
    func createTask(_ task: FezerTask) async throws -> FezerTask {
        print("TaskService: Creating task: \(task.title)")
        
        do {
            let taskInsert = TaskInsert(from: task)
            
            let response = try await supabase
                .from("tasks")
                .insert(taskInsert)
                .select()
                .single()
                .execute()
            
            let taskResponse = try JSONDecoder().decode(TaskResponse.self, from: response.data)
            
            guard let createdTask = FezerTask.fromResponse(taskResponse) else {
                throw TaskError.invalidData
            }
            
            print("✅ TaskService: Created task successfully")
            return createdTask
            
        } catch {
            print("❌ TaskService: Error creating task: \(error)")
            throw TaskError.createFailed(error.localizedDescription)
        }
    }
    
    /// Update a task
    func updateTask(_ task: FezerTask) async throws -> FezerTask {
        print("TaskService: Updating task: \(task.id)")
        
        do {
            let taskUpdate = TaskUpdateData(
                title: task.title,
                description: task.description,
                categoryId: task.categoryId,
                priority: task.priority,
                status: task.status,
                assignedTo: task.assignedTo,
                dueDate: task.dueDate,
                completedAt: task.completedAt,
                estimatedHours: task.estimatedHours,
                actualHours: task.actualHours,
                location: task.location,
                safetyRequirements: task.safetyRequirements,
                materialsNeeded: task.materialsNeeded,
                dependencies: task.dependencies
            )
            
            let response = try await supabase
                .from("tasks")
                .update(taskUpdate)
                .eq("id", value: task.id.uuidString)
                .select()
                .single()
                .execute()
            
            let taskResponse = try JSONDecoder().decode(TaskResponse.self, from: response.data)
            
            guard let updatedTask = FezerTask.fromResponse(taskResponse) else {
                throw TaskError.invalidData
            }
            
            print("✅ TaskService: Updated task successfully")
            return updatedTask
            
        } catch {
            print("❌ TaskService: Error updating task: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Delete a task
    func deleteTask(id: UUID) async throws {
        print("TaskService: Deleting task: \(id)")
        
        do {
            // First, delete related task updates, attachments, and checklist items
            async let deleteUpdates = supabase
                .from("task_updates")
                .delete()
                .eq("task_id", value: id.uuidString)
                .execute()
            
            async let deleteAttachments = supabase
                .from("task_attachments")
                .delete()
                .eq("task_id", value: id.uuidString)
                .execute()
            
            async let deleteChecklistItems = supabase
                .from("task_checklist_items")
                .delete()
                .eq("task_id", value: id.uuidString)
                .execute()
            
            // Wait for all deletions to complete
            let _ = try await deleteUpdates
            let _ = try await deleteAttachments  
            let _ = try await deleteChecklistItems
            
            // Finally, delete the task itself
            let _ = try await supabase
                .from("tasks")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            
            print("✅ TaskService: Deleted task successfully")
            
        } catch {
            print("❌ TaskService: Error deleting task: \(error)")
            throw TaskError.deleteFailed(error.localizedDescription)
        }
    }
    
    /// Assign task to user
    func assignTask(taskId: UUID, to userId: UUID) async throws {
        print("TaskService: Assigning task \(taskId) to user \(userId)")
        
        do {
            let taskUpdate = TaskUpdateData(
                status: .active, assignedTo: userId // Automatically move to active when assigned
            )
            
            let _ = try await supabase
                .from("tasks")
                .update(taskUpdate)
                .eq("id", value: taskId.uuidString)
                .execute()
            
            print("✅ TaskService: Assigned task successfully")
            
        } catch {
            print("❌ TaskService: Error assigning task: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Complete a task
    func completeTask(id: UUID, hoursLogged: Double? = nil) async throws {
        print("TaskService: Completing task: \(id)")
        
        do {
            let taskUpdate = TaskUpdateData(
                status: .completed,
                completedAt: Date(),
                actualHours: hoursLogged
            )
            
            let _ = try await supabase
                .from("tasks")
                .update(taskUpdate)
                .eq("id", value: id.uuidString)
                .execute()
            
            print("✅ TaskService: Completed task successfully")
            
        } catch {
            print("❌ TaskService: Error completing task: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Task Updates
    
    /// Fetch task updates
    func fetchTaskUpdates(for taskId: UUID) async throws -> [FezerTaskUpdate] {
        print("TaskService: Fetching updates for task: \(taskId)")
        
        do {
            let response = try await supabase
                .from("task_updates")
                .select("*")
                .eq("task_id", value: taskId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            
            let updateResponses = try JSONDecoder().decode([FezerTaskUpdateResponse].self, from: response.data)
            let updates = updateResponses.compactMap { FezerTaskUpdate.fromResponse($0) }
            
            print("✅ TaskService: Fetched \(updates.count) task updates")
            return updates
            
        } catch {
            print("❌ TaskService: Error fetching task updates: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Add task update
    func addTaskUpdate(_ update: FezerTaskUpdate) async throws -> FezerTaskUpdate {
        print("TaskService: Adding task update for task: \(update.taskId)")
        
        do {
            let updateInsert = FezerTaskUpdateInsert(from: update)
            
            let response = try await supabase
                .from("task_updates")
                .insert(updateInsert)
                .select()
                .single()
                .execute()
            
            let updateResponse = try JSONDecoder().decode(FezerTaskUpdateResponse.self, from: response.data)
            
            guard let createdUpdate = FezerTaskUpdate.fromResponse(updateResponse) else {
                throw TaskError.invalidData
            }
            
            print("✅ TaskService: Added task update successfully")
            return createdUpdate
            
        } catch {
            print("❌ TaskService: Error adding task update: \(error)")
            throw TaskError.createFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Task Statistics
    
    /// Get task statistics for a project
    func getTaskStatistics(for projectId: UUID? = nil) async throws -> TaskStatistics {
        print("TaskService: Getting task statistics")
        
        do {
            var queryBuilder = supabase
                .from("task_statistics")
                .select("*")
            
            if let projectId = projectId {
                queryBuilder = queryBuilder.eq("project_id", value: projectId.uuidString)
            } else {
                queryBuilder = queryBuilder.is("project_id", value: nil)
            }
            
            let response = try await queryBuilder.single().execute()
            
            let statisticsResponse = try JSONDecoder().decode(TaskStatisticsResponse.self, from: response.data)
            let statistics = TaskStatistics.fromResponse(statisticsResponse)
            
            print("✅ TaskService: Got task statistics successfully")
            return statistics
            
        } catch {
            print("❌ TaskService: Error getting task statistics: \(error)")
            
            // Return empty statistics if no data found
            return TaskStatistics(
                projectId: projectId,
                totalTasks: 0,
                completedTasks: 0,
                            activeTasks: 0,
            upcomingTasks: 0,
                overdueTasks: 0,
                urgentTasks: 0
            )
        }
    }
    
    /// Get my assigned tasks
    func getMyTasks(userId: UUID, includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks for user: \(userId)")
        
        return try await fetchTasks(
            assignedTo: userId,
            includeCompleted: includeCompleted
        )
    }
    
    /// Get all active tasks (including unassigned ones)
    func getAllActiveTasks(includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        print("TaskService: Fetching all active tasks")
        
        return try await fetchTasks(
            projectId: nil,
            assignedTo: nil, // Don't filter by assignedTo - get all tasks
            status: nil,
            priority: nil,
            categoryId: nil,
            includeCompleted: includeCompleted
        )
    }
    
    /// Get tasks available to me (assigned to me OR unassigned)
    func getMyAvailableTasks(userId: UUID, includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks available to user: \(userId)")
        
        do {
            var queryBuilder = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
            
            // Get tasks that are either assigned to me OR unassigned
            queryBuilder = queryBuilder.or("assigned_to.eq.\(userId.uuidString),assigned_to.is.null")
            
            if !includeCompleted {
                queryBuilder = queryBuilder.neq("status", value: FezerTaskStatus.completed.rawValue)
            }
            
            // Order by priority (urgent first) and due date
            let response = try await queryBuilder
                .order("priority", ascending: false)
                .order("due_date", ascending: true)
                .order("created_at", ascending: false)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { TaskDetailed.fromResponse($0) }
            
            print("✅ TaskService: Fetched \(tasks.count) available tasks")
            return tasks
            
        } catch {
            print("❌ TaskService: Error fetching available tasks: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Get overdue tasks
    func getOverdueTasks(projectId: UUID? = nil) async throws -> [TaskDetailed] {
        print("TaskService: Fetching overdue tasks")
        
        do {
            var queryBuilder = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
                .neq("status", value: FezerTaskStatus.completed.rawValue)
                .lt("due_date", value: iso8601Formatter.string(from: Date()))
            
            if let projectId = projectId {
                queryBuilder = queryBuilder.eq("project_id", value: projectId.uuidString)
            }
            
            let response = try await queryBuilder
                .order("due_date", ascending: true)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { TaskDetailed.fromResponse($0) }
            
            print("✅ TaskService: Fetched \(tasks.count) overdue tasks")
            return tasks
            
        } catch {
            print("❌ TaskService: Error fetching overdue tasks: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Get urgent tasks
    func getUrgentTasks(projectId: UUID? = nil) async throws -> [TaskDetailed] {
        print("TaskService: Fetching urgent tasks")
        
        return try await fetchTasks(
            projectId: projectId,
            priority: .urgent,
            includeCompleted: false
        )
    }
    
    /// Get tasks by status
    func getTasksByStatus(_ status: FezerTaskStatus, projectId: UUID? = nil) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks with status: \(status.displayName)")
        
        return try await fetchTasks(
            projectId: projectId,
            assignedTo: nil,
            status: status
        )
    }
    
    /// Get tasks for a specific user in a specific project
    func getTasksForUser(userId: UUID, projectId: UUID) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks for user \(userId) in project \(projectId)")
        
        return try await fetchTasks(
            projectId: projectId,
            assignedTo: userId,
            status: nil,
            priority: nil,
            categoryId: nil,
            includeCompleted: true
        )
    }

    // MARK: - Task Checklist Items
    
    /// Fetch checklist items for a task
    func fetchChecklistItems(for taskId: UUID) async throws -> [TaskChecklistItem] {
        print("TaskService: Fetching checklist items for task: \(taskId)")
        
        do {
            let response = try await supabase
                .from("task_checklist_items")
                .select("*")
                .eq("task_id", value: taskId.uuidString)
                .order("sort_order", ascending: true)
                .execute()
            
            let itemResponses = try JSONDecoder().decode([FezerTaskChecklistItemResponse].self, from: response.data)
            let items = itemResponses.compactMap { item -> TaskChecklistItem? in
                guard let id = UUID(uuidString: item.id),
                      let taskId = UUID(uuidString: item.task_id),
                      let createdAt = ISO8601DateFormatter().date(from: item.created_at) else {
                    return nil
                }
                
                let completedBy = item.completed_by.flatMap { UUID(uuidString: $0) }
                let completedAt = item.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
                
                return TaskChecklistItem(
                    id: id,
                    taskId: taskId,
                    itemText: item.item_text,
                    isCompleted: item.is_completed,
                    completedBy: completedBy,
                    completedAt: completedAt,
                    sortOrder: item.sort_order,
                    createdAt: createdAt
                )
            }
            
            print("✅ TaskService: Fetched \(items.count) checklist items")
            return items
            
        } catch {
            print("❌ TaskService: Error fetching checklist items: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Add checklist item to task
    func addChecklistItem(_ item: TaskChecklistItem) async throws -> TaskChecklistItem {
        print("TaskService: Adding checklist item to task: \(item.taskId)")
        
        do {
            let itemInsert = FezerTaskChecklistItemInsert(
                id: item.id.uuidString,
                task_id: item.taskId.uuidString,
                item_text: item.itemText,
                is_completed: item.isCompleted,
                sort_order: item.sortOrder,
                created_at: iso8601Formatter.string(from: item.createdAt)
            )
            
            let response = try await supabase
                .from("task_checklist_items")
                .insert(itemInsert)
                .select()
                .single()
                .execute()
            
            let itemResponse = try JSONDecoder().decode(FezerTaskChecklistItemResponse.self, from: response.data)
            
            guard let id = UUID(uuidString: itemResponse.id),
                  let taskId = UUID(uuidString: itemResponse.task_id),
                  let createdAt = ISO8601DateFormatter().date(from: itemResponse.created_at) else {
                throw TaskError.invalidData
            }
            
            let completedBy = itemResponse.completed_by.flatMap { UUID(uuidString: $0) }
            let completedAt = itemResponse.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
            
            let createdItem = TaskChecklistItem(
                id: id,
                taskId: taskId,
                itemText: itemResponse.item_text,
                isCompleted: itemResponse.is_completed,
                completedBy: completedBy,
                completedAt: completedAt,
                sortOrder: itemResponse.sort_order,
                createdAt: createdAt
            )
            
            print("✅ TaskService: Added checklist item successfully")
            return createdItem
            
        } catch {
            print("❌ TaskService: Error adding checklist item: \(error)")
            throw TaskError.createFailed(error.localizedDescription)
        }
    }
    
    /// Toggle checklist item completion
    func toggleChecklistItem(_ item: TaskChecklistItem, completedBy: UUID) async throws -> TaskChecklistItem {
        print("TaskService: Toggling checklist item: \(item.id)")
        
        do {
            let newCompletionState = !item.isCompleted
            let updateData = FezerTaskChecklistItemUpdate(
                is_completed: newCompletionState,
                completed_by: newCompletionState ? completedBy.uuidString : nil,
                completed_at: newCompletionState ? iso8601Formatter.string(from: Date()) : nil
            )
            
            let response = try await supabase
                .from("task_checklist_items")
                .update(updateData)
                .eq("id", value: item.id.uuidString)
                .select()
                .single()
                .execute()
            
            let itemResponse = try JSONDecoder().decode(FezerTaskChecklistItemResponse.self, from: response.data)
            
            guard let id = UUID(uuidString: itemResponse.id),
                  let taskId = UUID(uuidString: itemResponse.task_id),
                  let createdAt = ISO8601DateFormatter().date(from: itemResponse.created_at) else {
                throw TaskError.invalidData
            }
            
            let completedByUser = itemResponse.completed_by.flatMap { UUID(uuidString: $0) }
            let completedAt = itemResponse.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
            
            let updatedItem = TaskChecklistItem(
                id: id,
                taskId: taskId,
                itemText: itemResponse.item_text,
                isCompleted: itemResponse.is_completed,
                completedBy: completedByUser,
                completedAt: completedAt,
                sortOrder: itemResponse.sort_order,
                createdAt: createdAt
            )
            
            print("✅ TaskService: Toggled checklist item successfully")
            return updatedItem
            
        } catch {
            print("❌ TaskService: Error toggling checklist item: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Upload a file/image as a task attachment
    struct TaskAttachmentInsert: Encodable {
        let id: String
        let task_id: String
        let file_name: String
        let file_path: String
        let file_type: String
        let file_size: Int64
        let uploaded_by: String
        let description: String?
        let created_at: String
    }
    
    func uploadTaskAttachment(
        taskId: UUID,
        fileData: Data,
        fileName: String,
        fileType: String,
        description: String? = nil
    ) async throws {
        print("📎 TaskService: Starting upload - Task: \(taskId), File: \(fileName), Type: \(fileType), Size: \(fileData.count) bytes")
        
        // Generate a unique file path
        let uniqueFileName = "\(UUID().uuidString)_\(fileName)"
        let filePath = "tasks/\(taskId.uuidString)/\(uniqueFileName)"
        
        print("📎 TaskService: Generated file path: \(filePath)")
        
        // Upload to Supabase Storage (bucket: task-attachments)
        let storage = SupabaseService.shared.supabaseClient.storage
        let _ = try await storage
            .from("task-attachments")
            .upload(path: filePath, file: fileData, options: FileOptions(upsert: false))
        
        print("✅ TaskService: File uploaded to storage successfully")
        
        // Insert attachment record in DB
        let attachment = await TaskAttachment(
            taskId: taskId,
            fileName: fileName,
            filePath: filePath,
            fileType: fileType,
            fileSize: Int64(fileData.count),
            uploadedBy: AuthManager.shared.currentUser?.id ?? UUID(),
            description: description
        )
        
        let attachmentInsert = TaskAttachmentInsert(
            id: attachment.id.uuidString,
            task_id: attachment.taskId.uuidString,
            file_name: attachment.fileName,
            file_path: attachment.filePath,
            file_type: attachment.fileType,
            file_size: attachment.fileSize,
            uploaded_by: attachment.uploadedBy.uuidString,
            description: attachment.description,
            created_at: ISO8601DateFormatter().string(from: attachment.createdAt)
        )
        
        print("📎 TaskService: Inserting attachment record into database...")
        
        let _ = try await supabase
            .from("task_attachments")
            .insert(attachmentInsert)
            .execute()
        
        print("✅ TaskService: Task attachment uploaded and saved to database successfully - ID: \(attachment.id)")
    }

    /// Fetch task attachments
    func fetchTaskAttachments(for taskId: UUID) async throws -> [TaskAttachment] {
        print("TaskService: Fetching attachments for task: \(taskId)")
        do {
            let response = try await supabase
                .from("task_attachments")
                .select("*")
                .eq("task_id", value: taskId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            let attachmentResponses = try JSONDecoder().decode([FezerTaskAttachmentResponse].self, from: response.data)
            let attachments = attachmentResponses.compactMap { TaskAttachment.fromResponse($0) }
            print("✅ TaskService: Fetched \(attachments.count) task attachments")
            return attachments
        } catch {
            print("❌ TaskService: Error fetching task attachments: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
    }
}

// MARK: - Task Sharing Service
class TaskShareService {
    static let shared = TaskShareService()
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    private let iso = ISO8601DateFormatter()
    private init() {}
    
    // Create an invite (by email or userId) and return tokenized link URL
    func createInvite(taskId: UUID, inviteeEmail: String? = nil, inviteeUserId: UUID? = nil, expiresInHours: Int = 72) async throws -> TaskShareInvite {
        let id = UUID()
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let now = Date()
        let expires = Calendar.current.date(byAdding: .hour, value: expiresInHours, to: now)
        let insert = await TaskShareInviteInsert(
            id: id.uuidString,
            task_id: taskId.uuidString,
            inviter_id: (AuthManager.shared.currentUser?.id ?? UUID()).uuidString,
            invitee_email: inviteeEmail,
            invitee_user_id: inviteeUserId?.uuidString,
            token: token,
            status: TaskInviteStatus.pending.rawValue,
            created_at: iso.string(from: now),
            expires_at: expires.map { iso.string(from: $0) }
        )
        let response = try await supabase
            .from("task_share_invites")
            .insert(insert)
            .select()
            .single()
            .execute()
        let decoded = try JSONDecoder().decode(TaskShareInviteResponse.self, from: response.data)
        guard let invite = TaskShareInvite.fromResponse(decoded) else { throw TaskError.invalidData }
        return invite
    }
    
    // Fetch invite by token
    func fetchInvite(token: String) async throws -> TaskShareInvite {
        let response = try await supabase
            .from("task_share_invites")
            .select("*")
            .eq("token", value: token)
            .single()
            .execute()
        let decoded = try JSONDecoder().decode(TaskShareInviteResponse.self, from: response.data)
        guard let invite = TaskShareInvite.fromResponse(decoded) else { throw TaskError.invalidData }
        return invite
    }
    
    // Accept invite (creates collaborator row and marks invite accepted)
    func acceptInvite(token: String, by userId: UUID) async throws {
        // Load invite
        let invite = try await fetchInvite(token: token)
        guard invite.status == .pending else { throw TaskError.updateFailed("Invite not pending") }
        if let exp = invite.expiresAt, exp < Date() { throw TaskError.updateFailed("Invite expired") }
        // Create collaborator
        let collabInsert = TaskCollaboratorInsert(
            id: UUID().uuidString,
            task_id: invite.taskId.uuidString,
            user_id: userId.uuidString,
            created_at: iso.string(from: Date())
        )
        let _ = try await supabase
            .from("task_collaborators")
            .insert(collabInsert)
            .execute()
        // Update invite status
        let _ = try await supabase
            .from("task_share_invites")
            .update(["status": TaskInviteStatus.accepted.rawValue])
            .eq("id", value: invite.id.uuidString)
            .execute()
    }
    
    // Decline invite
    func declineInvite(token: String) async throws {
        let invite = try await fetchInvite(token: token)
        guard invite.status == .pending else { return }
        let _ = try await supabase
            .from("task_share_invites")
            .update(["status": TaskInviteStatus.declined.rawValue])
            .eq("id", value: invite.id.uuidString)
            .execute()
    }
    
    // Get tasks shared with a user (collaborators table join view expected)
    func fetchSharedTasks(for userId: UUID) async throws -> [TaskDetailed] {
        // Expect server view: shared_tasks_detailed joining task_collaborators -> tasks_detailed
        let response = try await supabase
            .from("shared_tasks_detailed")
            .select("*")
            .eq("user_id", value: userId.uuidString)
            .execute()
        let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
        return taskResponses.compactMap { TaskDetailed.fromResponse($0) }
    }
}

// MARK: - Task Errors
enum TaskError: LocalizedError {
    case fetchFailed(String)
    case createFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case invalidData
    case unauthorized
    
    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch tasks: \(message)"
        case .createFailed(let message):
            return "Failed to create task: \(message)"
        case .updateFailed(let message):
            return "Failed to update task: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete task: \(message)"
        case .invalidData:
            return "Invalid task data received"
        case .unauthorized:
            return "You don't have permission to perform this action"
        }
    }
} 
