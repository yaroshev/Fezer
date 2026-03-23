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
    
    /// Fetch tasks visible to a specific user (created by them, assigned to them, or explicitly shared)
    func fetchVisibleTasks(
        for userId: UUID,
        projectId: UUID? = nil,
        status: FezerTaskStatus? = nil,
        priority: FezerTaskPriority? = nil,
        categoryId: UUID? = nil,
        includeCompleted: Bool = true
    ) async throws -> [TaskDetailed] {
        print("TaskService: Fetching visible tasks for user: \(userId)")
        // 1) Created-by-me tasks (with optional filters)
        func createdByMeQuery() async throws -> [TaskDetailed] {
            var q = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
                .eq("created_by", value: userId.uuidString)
            if let projectId = projectId { q = q.eq("project_id", value: projectId.uuidString) }
            if let status = status { q = q.eq("status", value: status.rawValue) }
            if let priority = priority { q = q.eq("priority", value: priority.rawValue) }
            if let categoryId = categoryId { q = q.eq("category_id", value: categoryId.uuidString) }
            if !includeCompleted { q = q.neq("status", value: FezerTaskStatus.completed.rawValue) }
            let resp = try await q
                .order("priority", ascending: false)
                .order("due_date", ascending: true)
                .order("created_at", ascending: false)
                .execute()
            let arr = try JSONDecoder().decode([TaskDetailedResponse].self, from: resp.data)
            return arr.compactMap { TaskDetailed.fromResponse($0) }
        }
        
        // 2) Shared-with-me tasks (delegates to TaskShareService for view/collab handling)
        func sharedWithMeQuery() async throws -> [TaskDetailed] {
            var tasks = try await TaskShareService.shared.fetchSharedTasks(for: userId)
            // Apply client-side filters for project/status/priority/category/completion if provided
            if let projectId = projectId {
                tasks = tasks.filter { $0.projectId == projectId }
            }
            if let status = status {
                tasks = tasks.filter { $0.status == status }
            }
            if let priority = priority {
                tasks = tasks.filter { $0.priority == priority }
            }
            if let categoryId = categoryId {
                tasks = tasks.filter { $0.categoryId == categoryId }
            }
            if !includeCompleted {
                tasks = tasks.filter { $0.status != .completed }
            }
            return tasks
        }
        
        // 3) Assigned to me or unassigned but available to me
        func assignedToMeQuery() async throws -> [TaskDetailed] {
            var q = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
                .eq("assigned_to", value: userId.uuidString)
            if let projectId = projectId { q = q.eq("project_id", value: projectId.uuidString) }
            if let status = status { q = q.eq("status", value: status.rawValue) }
            if let priority = priority { q = q.eq("priority", value: priority.rawValue) }
            if let categoryId = categoryId { q = q.eq("category_id", value: categoryId.uuidString) }
            if !includeCompleted { q = q.neq("status", value: FezerTaskStatus.completed.rawValue) }
            let resp = try await q
                .order("priority", ascending: false)
                .order("due_date", ascending: true)
                .order("created_at", ascending: false)
                .execute()
            let arr = try JSONDecoder().decode([TaskDetailedResponse].self, from: resp.data)
            return arr.compactMap { TaskDetailed.fromResponse($0) }
        }
        
        async let mine = createdByMeQuery()
        async let shared = sharedWithMeQuery()
        async let assigned = assignedToMeQuery()
        let (a, b, c) = try await (mine, shared, assigned)
        var map: [UUID: TaskDetailed] = [:]
        for t in a { map[t.id] = t }
        for t in b { map[t.id] = t }
        for t in c { map[t.id] = t }
        let merged = Array(map.values)
            .sorted { (lhs, rhs) in
                // Sort by priority desc (using sortOrder), due_date asc, created_at desc similar to server ordering
                if lhs.priority != rhs.priority { return lhs.priority.sortOrder > rhs.priority.sortOrder }
                let lDue = lhs.dueDate ?? Date.distantFuture
                let rDue = rhs.dueDate ?? Date.distantFuture
                if lDue != rDue { return lDue < rDue }
                return lhs.createdAt > rhs.createdAt
            }
        print("TaskService: Visible tasks merged: created_by=\(a.count), shared=\(b.count), assigned=\(c.count) → unique=\(merged.count)")
        return merged
    }
    
    /// Fetch a single task by ID
    func fetchTask(id: UUID) async throws -> TaskDetailed {
        print("TaskService: Fetching task with visibility enforcement: \(id)")
        guard let currentUser = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        // Try to fetch task if created by or assigned to current user
        do {
            var q = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("id", value: id.uuidString)
                .or("created_by.eq.\(currentUser.id.uuidString),assigned_to.eq.\(currentUser.id.uuidString)")
                .limit(1)
            let resp = try await q.execute()
            if let arr = try? JSONDecoder().decode([TaskDetailedResponse].self, from: resp.data), let first = arr.first, let task = TaskDetailed.fromResponse(first) {
                print("✅ TaskService: Fetched task (creator/assignee) successfully")
                return task
            }
        } catch {
            // fall through to shared check
        }
        // Try shared-with-me view
        if let sharedTask = try await TaskShareService.shared.fetchSharedTask(taskId: id, userId: currentUser.id) {
            print("✅ TaskService: Fetched task (shared) successfully")
            return sharedTask
        }
        print("❌ TaskService: Task not visible to current user")
        throw TaskError.unauthorized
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
                projectId: task.projectId,
                companyId: task.companyId,
                locationId: task.locationId,
                priority: task.priority,
                status: task.status,
                assignedTo: task.assignedTo,
                startDate: task.startDate,
                dueDate: task.dueDate,
                completedAt: task.completedAt,
                estimatedHours: task.estimatedHours,
                actualHours: task.actualHours,
                progress: task.progress,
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
    
    /// Delete a task and all its descendants recursively
    func deleteTask(id: UUID) async throws {
        print("TaskService: Deleting task: \(id)")
        
        do {
            // Recursively delete all child tasks first
            let children = try await fetchChildTasks(parentId: id)
            for child in children {
                try await deleteTask(id: child.id)
            }

            // Delete related data for this task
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
            
            let _ = try await deleteUpdates
            let _ = try await deleteAttachments  
            let _ = try await deleteChecklistItems
            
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
                status: .active, assignedTo: userId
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
    
    /// Unassign current user from a task (leave)
    func unassignTask(taskId: UUID) async throws {
        print("TaskService: Unassigning task \(taskId)")
        
        struct UnassignPayload: Codable {
            let assigned_to: String?
            let status: String
            let updated_at: String
        }
        
        let payload = UnassignPayload(
            assigned_to: nil,
            status: FezerTaskStatus.upcoming.legacyValue,
            updated_at: ISO8601DateFormatter().string(from: Date())
        )
        
        do {
            let _ = try await supabase
                .from("tasks")
                .update(payload)
                .eq("id", value: taskId.uuidString)
                .execute()
            
            print("✅ TaskService: Unassigned task successfully")
        } catch {
            print("❌ TaskService: Error unassigning task: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Update assignee permissions for a task
    func updateTaskPermissions(taskId: UUID, canEdit: Bool, canComplete: Bool, canLeave: Bool) async throws {
        print("TaskService: Updating permissions for task \(taskId)")
        
        let update = TaskUpdateData(
            assigneeCanEdit: canEdit,
            assigneeCanComplete: canComplete,
            assigneeCanLeave: canLeave
        )
        
        do {
            let _ = try await supabase
                .from("tasks")
                .update(update)
                .eq("id", value: taskId.uuidString)
                .execute()
            
            print("✅ TaskService: Updated task permissions successfully")
        } catch {
            print("❌ TaskService: Error updating task permissions: \(error)")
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
            await MainActor.run {
                GamificationManager.shared.recordTaskCompleted()
            }
            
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

    /// Update an existing task update's content (comments only)
    func updateTaskUpdateContent(updateId: UUID, content: String) async throws -> FezerTaskUpdate {
        print("TaskService: Updating task update content: \(updateId)")
        struct UpdateBody: Codable { let content: String; let updated_at: String }
        let body = UpdateBody(content: content, updated_at: ISO8601DateFormatter().string(from: Date()))
        do {
            let response = try await supabase
                .from("task_updates")
                .update(body)
                .eq("id", value: updateId.uuidString)
                .select()
                .single()
                .execute()
            let updateResponse = try JSONDecoder().decode(FezerTaskUpdateResponse.self, from: response.data)
            guard let updated = FezerTaskUpdate.fromResponse(updateResponse) else { throw TaskError.invalidData }
            return updated
        } catch {
            print("❌ TaskService: Error updating task update: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }

    /// Delete a task update by id (comments and other updates)
    func deleteTaskUpdate(updateId: UUID) async throws {
        print("TaskService: Deleting task update: \(updateId)")
        do {
            let _ = try await supabase
                .from("task_updates")
                .delete()
                .eq("id", value: updateId.uuidString)
                .execute()
        } catch {
            print("❌ TaskService: Error deleting task update: \(error)")
            throw TaskError.deleteFailed(error.localizedDescription)
        }
    }

    /// Convenience: Add a progress update (0-100%)
    func addProgressUpdate(taskId: UUID, percent: Int, updatedBy: UUID) async throws -> FezerTaskUpdate {
        let clamped = max(0, min(100, percent))
        let update = FezerTaskUpdate(
            taskId: taskId,
            updatedBy: updatedBy,
            updateType: .progress,
            content: nil,
            oldValue: nil,
            newValue: String(clamped),
            photoUrl: nil,
            hoursLogged: nil
        )
        return try await addTaskUpdate(update)
    }

    // MARK: - Quick setters
    func setTaskStatus(taskId: UUID, status: FezerTaskStatus) async throws {
        let update = TaskUpdateData(status: status)
        let _ = try await supabase
            .from("tasks")
            .update(update)
            .eq("id", value: taskId.uuidString)
            .execute()
    }

    func setTaskPriority(taskId: UUID, priority: FezerTaskPriority) async throws {
        let update = TaskUpdateData(priority: priority)
        let _ = try await supabase
            .from("tasks")
            .update(update)
            .eq("id", value: taskId.uuidString)
            .execute()
    }

    func setTaskProject(taskId: UUID, projectId: UUID?) async throws {
        let update = TaskUpdateData(projectId: projectId)
        let _ = try await supabase
            .from("tasks")
            .update(update)
            .eq("id", value: taskId.uuidString)
            .execute()
    }

    /// Set task progress (0-100 numeric stored in DB)
    func setTaskProgress(taskId: UUID, percent: Int) async throws {
        let clamped = max(0, min(100, percent))
        let update = TaskUpdateData(progress: Double(clamped))
        let _ = try await supabase
            .from("tasks")
            .update(update)
            .eq("id", value: taskId.uuidString)
            .execute()
    }

	/// Set task progress and persist estimated/actual hours together
	func setTaskProgressAndHours(taskId: UUID, estimatedHours: Double?, actualHours: Double?, percent: Int) async throws {
		let clamped = max(0, min(100, percent))
		let update = TaskUpdateData(
			estimatedHours: estimatedHours,
			actualHours: actualHours,
			progress: Double(clamped)
		)
		let _ = try await supabase
			.from("tasks")
			.update(update)
			.eq("id", value: taskId.uuidString)
			.execute()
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
    
    /// Get tasks created by a specific user
    func getTasksCreatedBy(userId: UUID, includeCompleted: Bool = true) async throws -> [TaskDetailed] {
        print("TaskService: Fetching tasks created by user: \(userId)")
        do {
            var queryBuilder = supabase
                .from("tasks_detailed")
                .select("*")
                .eq("is_active", value: true)
                .eq("created_by", value: userId.uuidString)
            
            if !includeCompleted {
                queryBuilder = queryBuilder.neq("status", value: FezerTaskStatus.completed.rawValue)
            }
            
            let response = try await queryBuilder
                .order("priority", ascending: false)
                .order("due_date", ascending: true)
                .order("created_at", ascending: false)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { TaskDetailed.fromResponse($0) }
            print("✅ TaskService: Fetched \(tasks.count) tasks created by user")
            return tasks
        } catch {
            print("❌ TaskService: Error fetching creator tasks: \(error)")
            throw TaskError.fetchFailed(error.localizedDescription)
        }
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
    
    /// Fetch tasks assigned to any of the given users (e.g. team members). Excludes completed by default.
    func fetchTasksAssignedToUsers(_ userIds: [UUID], includeCompleted: Bool = false) async throws -> [TaskDetailed] {
        guard !userIds.isEmpty else { return [] }
        let ids = userIds.map { $0.uuidString }
        var queryBuilder = supabase
            .from("tasks_detailed")
            .select("*")
            .eq("is_active", value: true)
            .in("assigned_to", value: ids)
        if !includeCompleted {
            queryBuilder = queryBuilder.neq("status", value: FezerTaskStatus.completed.rawValue)
        }
        let response = try await queryBuilder
            .order("priority", ascending: false)
            .order("due_date", ascending: true)
            .order("created_at", ascending: false)
            .execute()
        let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
        return taskResponses.compactMap { TaskDetailed.fromResponse($0) }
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
    
    /// Get all tasks assigned to a user across all projects
    func getTasksForUserAllProjects(userId: UUID, includeCompleted: Bool = true) async throws -> [TaskDetailed] {
        print("TaskService: Fetching all tasks for user \(userId)")
        return try await fetchTasks(
            projectId: nil,
            assignedTo: userId,
            status: nil,
            priority: nil,
            categoryId: nil,
            includeCompleted: includeCompleted
        )
    }

    // MARK: - Sub-tasks (parent/child hierarchy)
    
    /// Fetch child tasks for a parent task
    func fetchChildTasks(parentId: UUID) async throws -> [TaskDetailed] {
        let response = try await supabase
            .from("tasks_detailed")
            .select("*")
            .eq("is_active", value: true)
            .eq("parent_task_id", value: parentId.uuidString)
            .order("created_at", ascending: true)
            .execute()
        let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
        return taskResponses.compactMap { TaskDetailed.fromResponse($0) }
    }
    
    /// Count of completed vs total child tasks for a parent
    func fetchChildTaskProgress(parentId: UUID) async throws -> (completed: Int, total: Int) {
        let children = try await fetchChildTasks(parentId: parentId)
        let completed = children.filter { $0.status == .completed }.count
        return (completed, children.count)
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
                let assignedTo = item.owner_id.flatMap { UUID(uuidString: $0) }
                
                return TaskChecklistItem(
                    id: id,
                    taskId: taskId,
                    itemText: item.item_text,
                    isCompleted: item.is_completed,
                    completedBy: completedBy,
                    completedAt: completedAt,
                    assignedTo: assignedTo,
                    sortOrder: item.sort_order,
                    comment: item.comment,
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
            let assignedTo = itemResponse.owner_id.flatMap { UUID(uuidString: $0) }
            
            let createdItem = TaskChecklistItem(
                id: id,
                taskId: taskId,
                itemText: itemResponse.item_text,
                isCompleted: itemResponse.is_completed,
                completedBy: completedBy,
                completedAt: completedAt,
                assignedTo: assignedTo,
                sortOrder: itemResponse.sort_order,
                comment: itemResponse.comment,
                createdAt: createdAt
            )
            
            print("✅ TaskService: Added checklist item successfully")
            return createdItem
            
        } catch {
            print("❌ TaskService: Error adding checklist item: \(error)")
            throw TaskError.createFailed(error.localizedDescription)
        }
    }
    
    /// Batch-add checklist items in a single request
    func addChecklistItems(_ items: [TaskChecklistItem]) async throws -> [TaskChecklistItem] {
        guard !items.isEmpty else { return [] }
        
        let inserts = items.map { item in
            FezerTaskChecklistItemInsert(
                id: item.id.uuidString,
                task_id: item.taskId.uuidString,
                item_text: item.itemText,
                is_completed: item.isCompleted,
                sort_order: item.sortOrder,
                created_at: iso8601Formatter.string(from: item.createdAt)
            )
        }
        
        let response = try await supabase
            .from("task_checklist_items")
            .insert(inserts)
            .select()
            .execute()
        
        let rows = try JSONDecoder().decode([FezerTaskChecklistItemResponse].self, from: response.data)
        let isoFormatter = ISO8601DateFormatter()
        
        return rows.compactMap { r in
            guard let id = UUID(uuidString: r.id),
                  let taskId = UUID(uuidString: r.task_id),
                  let createdAt = isoFormatter.date(from: r.created_at) else { return nil }
            return TaskChecklistItem(
                id: id,
                taskId: taskId,
                itemText: r.item_text,
                isCompleted: r.is_completed,
                completedBy: r.completed_by.flatMap { UUID(uuidString: $0) },
                completedAt: r.completed_at.flatMap { isoFormatter.date(from: $0) },
                assignedTo: r.owner_id.flatMap { UUID(uuidString: $0) },
                sortOrder: r.sort_order,
                comment: r.comment,
                createdAt: createdAt
            )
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
            let assignedTo = itemResponse.owner_id.flatMap { UUID(uuidString: $0) }
            
            let updatedItem = TaskChecklistItem(
                id: id,
                taskId: taskId,
                itemText: itemResponse.item_text,
                isCompleted: itemResponse.is_completed,
                completedBy: completedByUser,
                completedAt: completedAt,
                assignedTo: assignedTo,
                sortOrder: itemResponse.sort_order,
                comment: itemResponse.comment,
                createdAt: createdAt
            )
            
            print("✅ TaskService: Toggled checklist item successfully")
            return updatedItem
            
        } catch {
            print("❌ TaskService: Error toggling checklist item: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Update checklist item text
    func updateChecklistItem(_ item: TaskChecklistItem, itemText: String) async throws -> TaskChecklistItem {
        let updateData = FezerTaskChecklistItemTextUpdate(item_text: itemText)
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
        let completedBy = itemResponse.completed_by.flatMap { UUID(uuidString: $0) }
        let completedAt = itemResponse.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let assignedTo = itemResponse.owner_id.flatMap { UUID(uuidString: $0) }
        return TaskChecklistItem(
            id: id,
            taskId: taskId,
            itemText: itemResponse.item_text,
            isCompleted: itemResponse.is_completed,
            completedBy: completedBy,
            completedAt: completedAt,
            assignedTo: assignedTo,
            sortOrder: itemResponse.sort_order,
            comment: itemResponse.comment,
            createdAt: createdAt
        )
    }
    
    /// Assign checklist item to a user
    func assignChecklistItem(_ item: TaskChecklistItem, to userId: UUID?) async throws -> TaskChecklistItem {
        let updateData = FezerTaskChecklistItemAssignUpdate(owner_id: userId?.uuidString)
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
        let completedBy = itemResponse.completed_by.flatMap { UUID(uuidString: $0) }
        let completedAt = itemResponse.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let assignedTo = itemResponse.owner_id.flatMap { UUID(uuidString: $0) }
        return TaskChecklistItem(
            id: id,
            taskId: taskId,
            itemText: itemResponse.item_text,
            isCompleted: itemResponse.is_completed,
            completedBy: completedBy,
            completedAt: completedAt,
            assignedTo: assignedTo,
            sortOrder: itemResponse.sort_order,
            comment: itemResponse.comment,
            createdAt: createdAt
        )
    }
    
    /// Update checklist item comment
    func updateChecklistItemComment(_ item: TaskChecklistItem, comment: String?) async throws -> TaskChecklistItem {
        let updateData = FezerTaskChecklistItemCommentUpdate(comment: comment)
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
        let completedBy = itemResponse.completed_by.flatMap { UUID(uuidString: $0) }
        let completedAt = itemResponse.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let assignedTo = itemResponse.owner_id.flatMap { UUID(uuidString: $0) }
        return TaskChecklistItem(
            id: id,
            taskId: taskId,
            itemText: itemResponse.item_text,
            isCompleted: itemResponse.is_completed,
            completedBy: completedBy,
            completedAt: completedAt,
            assignedTo: assignedTo,
            sortOrder: itemResponse.sort_order,
            comment: itemResponse.comment,
            createdAt: createdAt
        )
    }

    /// Delete checklist item (and its attachments from storage)
    func deleteChecklistItem(_ item: TaskChecklistItem) async throws {
        let attachments = try await fetchChecklistItemAttachments(for: item.id)
        for att in attachments {
            try? await deleteChecklistItemAttachment(att)
        }
        try await supabase
            .from("task_checklist_items")
            .delete()
            .eq("id", value: item.id.uuidString)
            .execute()
    }

    // MARK: - Checklist Item Attachments

    func fetchChecklistItemAttachments(for checklistItemId: UUID) async throws -> [TaskChecklistItemAttachment] {
        let response = try await supabase
            .from("task_checklist_item_attachments")
            .select("*")
            .eq("checklist_item_id", value: checklistItemId.uuidString)
            .order("created_at", ascending: true)
            .execute()
        let rows = try JSONDecoder().decode([FezerTaskChecklistItemAttachmentResponse].self, from: response.data)
        let isoFormatter = ISO8601DateFormatter()
        return rows.compactMap { r in
            guard let id = UUID(uuidString: r.id),
                  let checklistItemId = UUID(uuidString: r.checklist_item_id),
                  let createdAt = isoFormatter.date(from: r.created_at) else { return nil }
            return TaskChecklistItemAttachment(
                id: id,
                checklistItemId: checklistItemId,
                fileName: r.file_name,
                filePath: r.file_path,
                fileType: r.file_type,
                fileSize: r.file_size,
                uploadedBy: r.uploaded_by.flatMap { UUID(uuidString: $0) },
                createdAt: createdAt
            )
        }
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
        let safeFileName = fileName.replacingOccurrences(of: "/", with: "_")
        let uniqueFileName = "\(UUID().uuidString)_\(safeFileName)"
        let filePath = "task_checklist_items/\(checklistItemId.uuidString)/\(uniqueFileName)"
        let storage = SupabaseService.shared.supabaseClient.storage
        let _ = try await storage
            .from("task-attachments")
            .upload(path: filePath, file: fileData, options: FileOptions(upsert: false))
        let attachment = TaskChecklistItemAttachment(
            checklistItemId: checklistItemId,
            fileName: safeFileName,
            filePath: filePath,
            fileType: fileType,
            fileSize: Int64(fileData.count),
            uploadedBy: authUserId
        )
        struct ChecklistItemAttachmentInsert: Encodable {
            let id: String
            let checklist_item_id: String
            let file_name: String
            let file_path: String
            let file_type: String
            let file_size: Int64
            let uploaded_by: String
            let created_at: String
        }
        let insert = ChecklistItemAttachmentInsert(
            id: attachment.id.uuidString,
            checklist_item_id: checklistItemId.uuidString,
            file_name: attachment.fileName,
            file_path: attachment.filePath,
            file_type: attachment.fileType,
            file_size: attachment.fileSize,
            uploaded_by: authUserId.uuidString,
            created_at: iso8601Formatter.string(from: attachment.createdAt)
        )
        let response = try await supabase
            .from("task_checklist_item_attachments")
            .insert(insert)
            .select()
            .single()
            .execute()
        let r = try JSONDecoder().decode(FezerTaskChecklistItemAttachmentResponse.self, from: response.data)
        guard let id = UUID(uuidString: r.id),
              let cid = UUID(uuidString: r.checklist_item_id),
              let createdAt = ISO8601DateFormatter().date(from: r.created_at) else {
            throw TaskError.invalidData
        }
        return TaskChecklistItemAttachment(
            id: id,
            checklistItemId: cid,
            fileName: r.file_name,
            filePath: r.file_path,
            fileType: r.file_type,
            fileSize: r.file_size,
            uploadedBy: r.uploaded_by.flatMap { UUID(uuidString: $0) },
            createdAt: createdAt
        )
    }

    func deleteChecklistItemAttachment(_ attachment: TaskChecklistItemAttachment) async throws {
        let storage = SupabaseService.shared.supabaseClient.storage
        _ = try? await storage
            .from("task-attachments")
            .remove(paths: [attachment.filePath])
        try await supabase
            .from("task_checklist_item_attachments")
            .delete()
            .eq("id", value: attachment.id.uuidString)
            .execute()
    }

    // MARK: - Bulk Checklist Operations

    func deleteChecklistItems(ids: [UUID]) async throws {
        guard !ids.isEmpty else { return }
        let idStrings = ids.map { $0.uuidString }
        try await supabase
            .from("task_checklist_items")
            .delete()
            .in("id", value: idStrings)
            .execute()
    }

    func setChecklistItemsCompletion(ids: [UUID], completed: Bool, completedBy: UUID) async throws {
        guard !ids.isEmpty else { return }
        let idStrings = ids.map { $0.uuidString }
        let now = iso8601Formatter.string(from: Date())
        let updateData = FezerTaskChecklistItemUpdate(
            is_completed: completed,
            completed_by: completed ? completedBy.uuidString : nil,
            completed_at: completed ? now : nil
        )
        try await supabase
            .from("task_checklist_items")
            .update(updateData)
            .in("id", value: idStrings)
            .execute()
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
    ) async throws -> TaskAttachment {
        print("📎 TaskService: Starting upload - Task: \(taskId), File: \(fileName), Type: \(fileType), Size: \(fileData.count) bytes")
        // Ensure authenticated session for RLS
        guard let session = try? await SupabaseService.shared.getCurrentSession(), let authUserId = UUID(uuidString: session.user.id.uuidString) else {
            throw TaskError.unauthorized
        }
        // Sanitize potentially unsafe file names (PhotosPicker identifiers can contain slashes)
        let safeFileName = fileName.replacingOccurrences(of: "/", with: "_")
        
        // Generate a unique file path
        let uniqueFileName = "\(UUID().uuidString)_\(safeFileName)"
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
            fileName: safeFileName,
            filePath: filePath,
            fileType: fileType,
            fileSize: Int64(fileData.count),
            uploadedBy: authUserId,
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
        
        do {
            let _ = try await supabase
                .from("task_attachments")
                .insert(attachmentInsert)
                .execute()
        } catch {
            // Surface clearer error for RLS violations
            if let pg = error as? PostgrestError, pg.code == "42501" {
                throw TaskError.unauthorized
            }
            throw error
        }
        
        print("✅ TaskService: Task attachment uploaded and saved to database successfully - ID: \(attachment.id)")
        return attachment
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

    // MARK: - Attachment Management (CRUD)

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

    /// Update attachment metadata (rename or change description)
    func updateTaskAttachmentMetadata(id: UUID, fileName: String? = nil, description: String? = nil) async throws -> TaskAttachment {
        do {
            let response = try await supabase
                .from("task_attachments")
                .update(TaskAttachmentUpdate(fileName: fileName, description: description))
                .eq("id", value: id.uuidString)
                .select()
                .single()
                .execute()
            let decoded = try JSONDecoder().decode(FezerTaskAttachmentResponse.self, from: response.data)
            guard let att = TaskAttachment.fromResponse(decoded) else { throw TaskError.invalidData }
            return att
        } catch {
            print("❌ TaskService: Error updating attachment: \(error)")
            throw TaskError.updateFailed(error.localizedDescription)
        }
    }

    /// Delete an attachment: remove from storage and delete DB row
    func deleteTaskAttachment(_ attachment: TaskAttachment) async throws {
        print("TaskService: Deleting attachment \(attachment.id) at \(attachment.filePath)")
        do {
            // Remove file from storage (ignore error to ensure DB row is removed)
            let storage = SupabaseService.shared.supabaseClient.storage
            _ = try? await storage
                .from("task-attachments")
                .remove(paths: [attachment.filePath])

            // Delete DB row
            let _ = try await supabase
                .from("task_attachments")
                .delete()
                .eq("id", value: attachment.id.uuidString)
                .execute()
        } catch {
            print("❌ TaskService: Error deleting attachment: \(error)")
            throw TaskError.deleteFailed(error.localizedDescription)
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
        // Ensure authenticated session; RLS requires auth.uid()
        guard let inviter = await AuthManager.shared.currentUser else {
            throw TaskError.unauthorized
        }
        let sessionOk = await SupabaseService.shared.hasValidSession()
        if !sessionOk { throw TaskError.unauthorized }
        let id = UUID()
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let now = Date()
        let expires = Calendar.current.date(byAdding: .hour, value: expiresInHours, to: now)
        let insert = await TaskShareInviteInsert(
            id: id.uuidString,
            task_id: taskId.uuidString,
            inviter_id: inviter.id.uuidString,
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
    
    // Accept invite (server-side RPC to avoid RLS edge cases)
    func acceptInvite(token: String, by userId: UUID) async throws {
        // Prefer RPC to atomically validate + insert + update
        do {
            let _ = try await SupabaseService.shared.supabaseClient
                .schema("api")
                .rpc("accept_task_invite", params: ["invite_token": token])
                .execute()
            // Post-RPC verification: ensure collaborator row exists and invite is marked accepted
            // Some environments may have an older RPC deployed that doesn't insert collaborators
            // or update invite status consistently. We defensively reconcile here.
            let invite = try await fetchInvite(token: token)
            // Check if collaborator already exists
            let collabCheckResp = try await supabase
                .from("task_collaborators")
                .select("id")
                .eq("task_id", value: invite.taskId.uuidString)
                .eq("user_id", value: userId.uuidString)
                .limit(1)
                .execute()
            var hasCollaborator = false
            if let arr = try? JSONSerialization.jsonObject(with: collabCheckResp.data) as? [[String: Any]] {
                hasCollaborator = !(arr.first == nil)
            }
            if !hasCollaborator {
                // Insert collaborator row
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
            }
            // Ensure invite shows as accepted
            if invite.status != .accepted {
                let _ = try await supabase
                    .from("task_share_invites")
                    .update(["status": TaskInviteStatus.accepted.rawValue])
                    .eq("id", value: invite.id.uuidString)
                    .execute()
            }
            return
        } catch {
            // Fallback (legacy path) if RPC not present
            let invite = try await fetchInvite(token: token)
            guard invite.status == .pending else { throw TaskError.updateFailed("Invite not pending") }
            if let exp = invite.expiresAt, exp < Date() { throw TaskError.updateFailed("Invite expired") }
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
            let _ = try await supabase
                .from("task_share_invites")
                .update(["status": TaskInviteStatus.accepted.rawValue])
                .eq("id", value: invite.id.uuidString)
                .execute()
        }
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
        // Prefer server view: shared_tasks_detailed joining task_collaborators -> tasks_detailed
        do {
            let response = try await supabase
                .from("shared_tasks_detailed")
                .select("*")
                .eq("user_id", value: userId.uuidString)
                .execute()
            if let arr = try? JSONDecoder().decode([TaskDetailedResponse].self, from: response.data) {
                let tasks = arr.compactMap { TaskDetailed.fromResponse($0) }
                if !tasks.isEmpty { return tasks }
            }
        } catch {
            // Fall through to collab-based fetch
        }
        // Fallback: fetch collaborator rows, then fetch tasks by ids (single IN query)
        let collabResp = try await supabase
            .from("task_collaborators")
            .select("task_id")
            .eq("user_id", value: userId.uuidString)
            .execute()
        guard let json = try? JSONSerialization.jsonObject(with: collabResp.data) as? [[String: Any]] else { return [] }
        let ids: [String] = json.compactMap { $0["task_id"] as? String }
        guard !ids.isEmpty else { return [] }
        let tasksResp = try await supabase
            .from("tasks_detailed")
            .select("*")
            .in("id", value: ids)
            .execute()
        let taskResponses = try JSONDecoder().decode([TaskDetailedResponse].self, from: tasksResp.data)
        return taskResponses.compactMap { TaskDetailed.fromResponse($0) }
    }
    
    // Fetch a single shared task by id for a specific user (RLS-safe)
    func fetchSharedTask(taskId: UUID, userId: UUID) async throws -> TaskDetailed? {
        let response = try await supabase
            .from("shared_tasks_detailed")
            .select("*")
            .eq("user_id", value: userId.uuidString)
            .eq("id", value: taskId.uuidString)
            .limit(1)
            .execute()
        if let arr = try? JSONDecoder().decode([TaskDetailedResponse].self, from: response.data),
           let first = arr.first {
            return TaskDetailed.fromResponse(first)
        }
        return nil
    }

    // MARK: - New: Listing & Management for Participants and Invites
    
    func fetchInvitesForTask(taskId: UUID) async throws -> [TaskShareInvite] {
        let response = try await supabase
            .from("task_share_invites")
            .select("*")
            .eq("task_id", value: taskId.uuidString)
            .order("created_at", ascending: false)
            .execute()
        let decoded = try JSONDecoder().decode([TaskShareInviteResponse].self, from: response.data)
        return decoded.compactMap { TaskShareInvite.fromResponse($0) }
    }

    func fetchCollaboratorsForTask(taskId: UUID) async throws -> [TaskCollaborator] {
        let response = try await supabase
            .from("task_collaborators")
            .select("*")
            .eq("task_id", value: taskId.uuidString)
            .order("created_at", ascending: true)
            .execute()
        let decoded = try JSONDecoder().decode([TaskCollaboratorResponse].self, from: response.data)
        return decoded.compactMap { TaskCollaborator.fromResponse($0) }
    }

    func revokeInvite(inviteId: UUID) async throws {
        let _ = try await supabase
            .from("task_share_invites")
            .update(["status": TaskInviteStatus.declined.rawValue])
            .eq("id", value: inviteId.uuidString)
            .execute()
    }

    func removeCollaborator(collaboratorId: UUID) async throws {
        let _ = try await supabase
            .from("task_collaborators")
            .delete()
            .eq("id", value: collaboratorId.uuidString)
            .execute()
    }

    /// Updates `can_edit` / `can_complete` / `can_leave` for one collaborator row (see migration `task_collaborators_permissions`).
    func updateCollaboratorPermissions(collaboratorId: UUID, canEdit: Bool, canComplete: Bool, canLeave: Bool) async throws {
        struct Patch: Encodable {
            let can_edit: Bool
            let can_complete: Bool
            let can_leave: Bool
        }
        let patch = Patch(can_edit: canEdit, can_complete: canComplete, can_leave: canLeave)
        let _ = try await supabase
            .from("task_collaborators")
            .update(patch)
            .eq("id", value: collaboratorId.uuidString)
            .execute()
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
