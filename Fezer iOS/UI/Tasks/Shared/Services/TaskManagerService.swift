import Foundation
import SwiftUI
import Combine

// MARK: - Shared Task Manager Service
/// Shared service for task management across all access points
/// Follows service pattern for shared functionality
@MainActor
class TaskManagerService: ObservableObject {
    static let shared = TaskManagerService()
    
    // Services
    private let store = Store.shared
    private let authManager = AuthManager.shared
    
    // Published properties for UI
    @Published var tasks: [TaskDetailed] = []
    @Published var taskCategories: [TaskCategory] = []
    @Published var taskStatistics: TaskStats?
    @Published var myTasks: [TaskDetailed] = []
    @Published var overdueTasks: [TaskDetailed] = []
    @Published var urgentTasks: [TaskDetailed] = []
    
    // Loading states
    @Published var isLoading = false
    @Published var isCreatingTask = false
    @Published var isUpdatingTask = false
    
    // Error handling
    @Published var errorMessage: String?
    @Published var showingError = false
    
    // Filters
    @Published var selectedProject: UUID?
    @Published var selectedCategory: UUID?
    @Published var selectedStatus: FezerTaskStatus?
    @Published var selectedPriority: FezerTaskPriority?
    @Published var includeCompleted = false
    @Published var showOnlyMyTasks = false
    
    // Search
    @Published var searchText = ""
    
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        setupSearchBinding()
    }
    
    // MARK: - Setup
    
    private func setupSearchBinding() {
        // Debounce search to avoid excessive API calls
        $searchText
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                Task {
                    await self?.filterTasks()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Task Categories
    
    /// Load task categories
    func loadTaskCategories() async {
        do {
            let objs = try await store.taskCategories()
            taskCategories = objs.map { obj in
                TaskCategory(
                    id: obj.id,
                    name: obj.name,
                    description: obj.notes,
                    color: obj.color ?? "blue",
                    icon: obj.icon ?? "list.bullet",
                    isActive: true,
                    createdAt: obj.createdAt,
                    updatedAt: obj.updatedAt
                )
            }
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    // MARK: - Tasks Loading
    
    /// Load all tasks with current filters
    func loadTasks() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        
        do {
            guard let currentUser = authManager.currentUser else {
                errorMessage = "User not authenticated"
                showingError = true
                return
            }
            // Always scope to tasks visible to the current user to avoid leaks
            var fetchedTasks = try await store.visibleTasks(
                userId: currentUser.id,
                includeCompleted: includeCompleted,
                limit: 500
            ).map { $0.asTaskDetailed() }
            if let p = selectedProject {
                fetchedTasks = fetchedTasks.filter { $0.projectId == p }
            }
            if let s = selectedStatus {
                fetchedTasks = fetchedTasks.filter { $0.status == s }
            }
            if let pr = selectedPriority {
                fetchedTasks = fetchedTasks.filter { $0.priority == pr }
            }
            if let c = selectedCategory {
                fetchedTasks = fetchedTasks.filter { $0.categoryId == c }
            }

            tasks = fetchedTasks
            await filterTasks()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Load my assigned tasks
    func loadMyTasks() async {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return
        }
        
        do {
            let fetchedTasks = try await store.visibleTasks(
                userId: currentUser.id,
                includeCompleted: includeCompleted
            ).map { $0.asTaskDetailed() }

            myTasks = fetchedTasks
        } catch {
            // Fallback: try to load visible tasks to test basic connectivity
            do {
                guard let currentUser = authManager.currentUser else { throw TaskError.unauthorized }
                let visibleTasks = try await store.visibleTasks(userId: currentUser.id, includeCompleted: false)
                    .map { $0.asTaskDetailed() }
                myTasks = visibleTasks
            } catch {
                errorMessage = "Unable to connect to tasks database: \(error.localizedDescription)"
                showingError = true
            }
        }
    }
    
    /// Load overdue tasks
    func loadOverdueTasks() async {
        do {
            guard let userId = authManager.currentUser?.id else { return }
            var fetchedTasks = try await store.overdueTasks(mergeSharedWithUserId: userId).map { $0.asTaskDetailed() }
            if let p = selectedProject {
                fetchedTasks = fetchedTasks.filter { $0.projectId == p }
            }
            overdueTasks = fetchedTasks
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Load urgent tasks
    func loadUrgentTasks() async {
        do {
            guard let userId = authManager.currentUser?.id else { return }
            var fetchedTasks = try await store.urgentTasks(mergeSharedWithUserId: userId).map { $0.asTaskDetailed() }
            if let p = selectedProject {
                fetchedTasks = fetchedTasks.filter { $0.projectId == p }
            }
            urgentTasks = fetchedTasks
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Load task statistics
    func loadTaskStatistics() async {
        do {
            let statistics = try await TaskEngine.statistics(createdBy: nil, projectId: selectedProject)
            taskStatistics = statistics
        } catch {
            // Don't show error for statistics as it's not critical
        }
    }
    
    // MARK: - Task Operations
    
    /// Create a new task
    func createTask(
        title: String,
        description: String?,
        categoryId: UUID?,
        projectId: UUID?,
        priority: FezerTaskPriority,
        assignedTo: UUID?,
        dueDate: Date?,
        estimatedHours: Double?,
        location: String?,
        safetyRequirements: String?,
        materialsNeeded: String?,
        dependencies: String?
    ) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        isCreatingTask = true
        defer { isCreatingTask = false }
        errorMessage = nil
        
        do {
            let orgId = try await store.ensurePersonalOrgId()
            _ = try await store.createTask(
                title: title,
                orgId: orgId,
                description: description,
                priority: priority,
                status: .upcoming,
                assignedTo: assignedTo,
                projectId: projectId,
                categoryId: categoryId,
                dueDate: dueDate,
                estimatedHours: estimatedHours,
                safetyRequirements: safetyRequirements,
                materialsNeeded: materialsNeeded,
                dependencies: dependencies,
                createdBy: currentUser.id
            )
            
            // Refresh tasks list
            await loadTasks()
            await loadMyTasks()
            await loadTaskStatistics()
            
            return true
            
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Update an existing task
    func updateTask(_ task: TaskDetailed) async -> Bool {
        isUpdatingTask = true
        defer { isUpdatingTask = false }
        errorMessage = nil
        
        do {
            guard var obj = try await store.object(id: task.id) else { throw TaskError.invalidData }
            let previousLocationId = obj.locationId
            try await applyTaskScheduleEdits(task, to: &obj)
            try await store.update(obj)

            if task.locationId != previousLocationId {
                try await store.syncTaskScheduleSiteLocation(
                    taskId: task.id,
                    orgId: obj.orgId,
                    siteId: task.locationId,
                    locationPath: task.locationPath,
                    locationName: task.locationName,
                    locationCode: task.locationCode,
                    recordedBy: authManager.currentUser?.id
                )
            }
            
            // Update local tasks array
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index] = task
            }
            
            // Refresh related lists
            await loadMyTasks()
            await loadTaskStatistics()
            
            return true
            
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Delete a task
    func deleteTask(_ task: TaskDetailed) async -> Bool {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        
        do {
            try await store.deleteTask(task.id)
            
            // Remove from local arrays
            tasks.removeAll { $0.id == task.id }
            myTasks.removeAll { $0.id == task.id }
            overdueTasks.removeAll { $0.id == task.id }
            urgentTasks.removeAll { $0.id == task.id }
            
            await loadTaskStatistics()
            
            return true
            
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Assign task to user
    func assignTask(_ task: TaskDetailed, to userId: UUID) async -> Bool {
        isUpdatingTask = true
        defer { isUpdatingTask = false }
        errorMessage = nil
        
        do {
            guard let actorId = authManager.currentUser?.id else {
                errorMessage = "User not authenticated"
                showingError = true
                return false
            }
            try await store.assignTask(task.id, to: userId, by: actorId)
            
            // Update local task
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].assignedTo = userId
                tasks[index].status = .active
            }
            
            await loadMyTasks()
            await loadTaskStatistics()
            
            return true
            
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Complete a task
    func completeTask(_ task: TaskDetailed, hoursLogged: Double? = nil) async -> Bool {
        isUpdatingTask = true
        defer { isUpdatingTask = false }
        errorMessage = nil
        
        do {
            guard let actorId = authManager.currentUser?.id else {
                errorMessage = "User not authenticated"
                showingError = true
                return false
            }
            try await store.completeTask(task.id, by: actorId, hoursLogged: hoursLogged)

            if let index = tasks.firstIndex(where: { $0.id == task.id }),
               let fresh = try? await store.object(id: task.id) {
                tasks[index].status = fresh.taskStatus
                tasks[index].completedAt = fresh.completedAt
                if let hoursLogged = hoursLogged {
                    tasks[index].actualHours = hoursLogged
                }
            }
            
            await loadMyTasks()
            await loadTaskStatistics()
            
            return true
            
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }

    /// Leave a task (unassign self)
    func leaveTask(_ task: TaskDetailed) async -> Bool {
        isUpdatingTask = true
        defer { isUpdatingTask = false }
        errorMessage = nil
        do {
            guard let actorId = authManager.currentUser?.id else {
                errorMessage = "User not authenticated"
                showingError = true
                return false
            }
            try await store.unassignTask(task.id, by: actorId)
            tasks.removeAll { $0.id == task.id }
            myTasks.removeAll { $0.id == task.id }
            await loadTaskStatistics()
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }

    /// Activate a task (set status to .active)
    func activateTask(_ task: TaskDetailed) async -> Bool {
        isUpdatingTask = true
        defer { isUpdatingTask = false }
        errorMessage = nil
        do {
            guard let actorId = authManager.currentUser?.id else {
                errorMessage = "User not authenticated"
                showingError = true
                return false
            }
            try await store.setTaskStatus(task.id, status: .active, by: actorId)
            // Update local copies
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].status = .active
            }
            if let index = myTasks.firstIndex(where: { $0.id == task.id }) {
                myTasks[index].status = .active
            }
            await loadTaskStatistics()
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }

    /// Persists schedule + content fields from the UI model onto the `api.object` task row (including `meta.location_id` and denormalized site labels for other org members).
    private func applyTaskScheduleEdits(_ task: TaskDetailed, to obj: inout Obj) async throws {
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
        obj.assigneeCanEdit = task.assigneeCanEdit
        obj.assigneeCanComplete = task.assigneeCanComplete
        obj.assigneeCanLeave = task.assigneeCanLeave
        obj.assigneeCanInvite = task.assigneeCanInvite
        obj.updatedAt = Date()

        obj.locationId = task.locationId
        if task.locationId == nil {
            obj.locationName = nil
            obj.locationPath = nil
            obj.locationCode = nil
            obj.locationTypeName = nil
        } else {
            if let n = task.locationName, !n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                obj.locationName = n
            }
            if let p = task.locationPath, !p.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                obj.locationPath = p
            }
            if let c = task.locationCode, !c.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                obj.locationCode = c
            }
            if let t = task.locationTypeName, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                obj.locationTypeName = t
            }
            if let siteId = task.locationId,
               let site = try await store.object(id: siteId),
               site.type == V2ObjectType.site.rawValue {
                obj.locationName = obj.locationName ?? site.name
                obj.locationPath = obj.locationPath ?? site.name
                obj.locationCode = obj.locationCode ?? site.code
                obj.locationTypeName = obj.locationTypeName ?? site.locationType
            }
        }
    }
    
    // MARK: - Filtering and Search
    
    /// Apply search filter to tasks
    private func filterTasks() async {
        if searchText.isEmpty {
            return // No need to filter if search is empty
        }
        
        let searchTerm = searchText.lowercased()
        
        // Filter tasks based on search text
        // This is a local filter - you might want to implement server-side search for better performance
        tasks = tasks.filter { task in
            task.title.lowercased().contains(searchTerm) ||
            task.description?.lowercased().contains(searchTerm) == true ||
            task.categoryName?.lowercased().contains(searchTerm) == true ||
            task.projectName?.lowercased().contains(searchTerm) == true ||
            task.location?.lowercased().contains(searchTerm) == true
        }
    }
    
    /// Clear all filters
    func clearFilters() {
        selectedProject = nil
        selectedCategory = nil
        selectedStatus = nil
        selectedPriority = nil
        includeCompleted = false
        showOnlyMyTasks = false
        searchText = ""
        
        Task {
            await loadTasks()
        }
    }
    
    /// Apply filter and reload tasks
    func applyFilters() async {
        await loadTasks()
    }
    
    // MARK: - Computed Properties
    
    /// Get filtered tasks
    var filteredTasks: [TaskDetailed] {
        return tasks
    }
    
    /// Get tasks by status
    func getTasks(by status: FezerTaskStatus) -> [TaskDetailed] {
        return tasks.filter { $0.status == status }
    }
    
    /// Get tasks by priority
    func getTasks(by priority: FezerTaskPriority) -> [TaskDetailed] {
        return tasks.filter { $0.priority == priority }
    }
    
    /// Get tasks by category
    func getTasks(by categoryId: UUID) -> [TaskDetailed] {
        return tasks.filter { $0.categoryId == categoryId }
    }
    
    /// Check if user can manage tasks
    var canManageTasks: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .developer
    }
    
    /// Check if user can create tasks
    var canCreateTasks: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .user
    }
    
    /// Check if user can assign tasks
    var canAssignTasks: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .developer
    }
    
    /// Check if user can view tasks
    var canViewTasks: Bool {
        return authManager.currentUser != nil
    }
    
    // MARK: - Refresh and Load All Data
    
    /// Refresh all task data
    func refreshAllData() async {
        // Load categories first
        await loadTaskCategories()
        
        // Then load all task data in parallel
        async let tasksTask = loadTasks()
        async let myTasksTask = loadMyTasks()
        async let overdueTasksTask = loadOverdueTasks()
        async let urgentTasksTask = loadUrgentTasks()
        async let statisticsTask = loadTaskStatistics()
        
        await tasksTask
        await myTasksTask
        await overdueTasksTask
        await urgentTasksTask
        await statisticsTask
    }
    
    /// Initialize task manager (call this when app loads)
    func initialize() async {
        await refreshAllData()
    }
    
    // MARK: - Utility Methods
    
    /// Clear error state
    func clearError() {
        errorMessage = nil
        showingError = false
    }
    
    /// Get task by ID
    func getTask(by id: UUID) -> TaskDetailed? {
        return tasks.first { $0.id == id }
    }
    
    /// Get category by ID
    func getCategory(by id: UUID) -> TaskCategory? {
        return taskCategories.first { $0.id == id }
    }
    
    /// Get category color
    func getCategoryColor(for categoryId: UUID?) -> Color {
        guard let categoryId = categoryId,
              let category = getCategory(by: categoryId) else {
            return .gray
        }
        
        return Color(category.color)
    }
    
    /// Get priority color
    func getPriorityColor(for priority: FezerTaskPriority) -> Color {
        switch priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case .urgent:
            return .red
        case .extreme:
            return .red
        }
    }
    
    /// Get status color
    func getStatusColor(for status: FezerTaskStatus) -> Color {
        switch status {
        case .upcoming:
            return .gray
        case .active:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        case .cancelled:
            return .red
        case .pendingCompletionReview:
            return .teal
        }
    }
    
    /// Format task summary for display
    func getTaskSummary() -> String {
        let total = tasks.count
        let completed = getTasks(by: .completed).count
        let active = getTasks(by: .active).count
        let overdue = overdueTasks.count
        
        return "\(total) total, \(completed) completed, \(active) active, \(overdue) overdue"
    }
    
    // Expose current user for views
    var currentUser: User? {
        AuthManager.shared.currentUser
    }
}
