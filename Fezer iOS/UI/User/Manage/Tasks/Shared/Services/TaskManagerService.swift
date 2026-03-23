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
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    
    // Published properties for UI
    @Published var tasks: [TaskDetailed] = []
    @Published var taskCategories: [TaskCategory] = []
    @Published var taskStatistics: TaskStatistics?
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
        print("🔍 TaskManager: Loading task categories")
        
        do {
            let categories = try await taskService.fetchTaskCategories()
            taskCategories = categories
            print("✅ TaskManager: Loaded \(categories.count) task categories")
        } catch {
            print("❌ TaskManager: Error loading task categories: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    // MARK: - Tasks Loading
    
    /// Load all tasks with current filters
    func loadTasks() async {
        print("🔍 TaskManager: Loading tasks")
        isLoading = true
        errorMessage = nil
        
        do {
            guard let currentUser = authManager.currentUser else {
                errorMessage = "User not authenticated"
                showingError = true
                isLoading = false
                return
            }
            // Always scope to tasks visible to the current user to avoid leaks
            let fetchedTasks = try await taskService.fetchVisibleTasks(
                for: currentUser.id,
                projectId: selectedProject,
                status: selectedStatus,
                priority: selectedPriority,
                categoryId: selectedCategory,
                includeCompleted: includeCompleted
            )
            
            tasks = fetchedTasks
            await filterTasks()
            
            print("✅ TaskManager: Loaded \(tasks.count) tasks")
        } catch {
            print("❌ TaskManager: Error loading tasks: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
    }
    
    /// Load my assigned tasks
    func loadMyTasks() async {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return
        }
        
        print("🔍 TaskManager: Loading available tasks for user: \(currentUser.id)")
        
        do {
            // Use getMyAvailableTasks to get both assigned tasks AND unassigned tasks
            let fetchedTasks = try await taskService.getMyAvailableTasks(
                userId: currentUser.id,
                includeCompleted: includeCompleted
            )
            
            myTasks = fetchedTasks
            print("✅ TaskManager: Loaded \(fetchedTasks.count) available tasks (assigned + unassigned)")
        } catch {
            print("❌ TaskManager: Error loading available tasks: \(error)")
            
            // Fallback: try to load visible tasks to test basic connectivity
            do {
                print("🔄 TaskManager: Trying fallback - loading visible tasks")
                guard let currentUser = authManager.currentUser else { throw TaskError.unauthorized }
                let visibleTasks = try await taskService.fetchVisibleTasks(for: currentUser.id, includeCompleted: false)
                myTasks = visibleTasks
                print("✅ TaskManager: Fallback successful - loaded \(visibleTasks.count) visible tasks")
            } catch {
                print("❌ TaskManager: Fallback also failed: \(error)")
                errorMessage = "Unable to connect to tasks database: \(error.localizedDescription)"
            showingError = true
            }
        }
    }
    
    /// Load overdue tasks
    func loadOverdueTasks() async {
        print("🔍 TaskManager: Loading overdue tasks")
        
        do {
            let fetchedTasks = try await taskService.getOverdueTasks(projectId: selectedProject)
            overdueTasks = fetchedTasks
            print("✅ TaskManager: Loaded \(fetchedTasks.count) overdue tasks")
        } catch {
            print("❌ TaskManager: Error loading overdue tasks: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Load urgent tasks
    func loadUrgentTasks() async {
        print("🔍 TaskManager: Loading urgent tasks")
        
        do {
            let fetchedTasks = try await taskService.getUrgentTasks(projectId: selectedProject)
            urgentTasks = fetchedTasks
            print("✅ TaskManager: Loaded \(fetchedTasks.count) urgent tasks")
        } catch {
            print("❌ TaskManager: Error loading urgent tasks: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Load task statistics
    func loadTaskStatistics() async {
        print("🔍 TaskManager: Loading task statistics")
        
        do {
            let statistics = try await taskService.getTaskStatistics(for: selectedProject)
            taskStatistics = statistics
            print("✅ TaskManager: Loaded task statistics")
        } catch {
            print("❌ TaskManager: Error loading task statistics: \(error)")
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
        
        print("🔍 TaskManager: Creating task: \(title)")
        isCreatingTask = true
        errorMessage = nil
        
        do {
            let task = FezerTask(
                title: title,
                description: description,
                categoryId: categoryId,
                projectId: projectId,
                priority: priority,
                assignedTo: assignedTo,
                createdBy: currentUser.id,
                dueDate: dueDate,
                estimatedHours: estimatedHours,
                location: location,
                safetyRequirements: safetyRequirements,
                materialsNeeded: materialsNeeded,
                dependencies: dependencies
            )
            
            let _ = try await taskService.createTask(task)
            
            // Refresh tasks list
            await loadTasks()
            await loadMyTasks()
            await loadTaskStatistics()
            
            print("✅ TaskManager: Task created successfully")
            return true
            
        } catch {
            print("❌ TaskManager: Error creating task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isCreatingTask = false
    }
    
    /// Update an existing task
    func updateTask(_ task: TaskDetailed) async -> Bool {
        print("🔍 TaskManager: Updating task: \(task.title)")
        isUpdatingTask = true
        errorMessage = nil
        
        do {
            // Convert TaskDetailed to FezerTask for update
            let taskToUpdate = FezerTask(
                id: task.id,
                title: task.title,
                description: task.description,
                categoryId: task.categoryId,
                projectId: task.projectId,
                parentTaskId: task.parentTaskId,
                companyId: task.companyId,
                locationId: task.locationId,
                priority: task.priority,
                status: task.status,
                assignedTo: task.assignedTo,
                assignedTeams: [],
                createdBy: task.createdBy,
                startDate: task.startDate,
                dueDate: task.dueDate,
                completedAt: task.completedAt,
                estimatedHours: task.estimatedHours,
                actualHours: task.actualHours,
                location: task.location,
                safetyRequirements: task.safetyRequirements,
                materialsNeeded: task.materialsNeeded,
                dependencies: task.dependencies,
                createdAt: task.createdAt,
                updatedAt: task.updatedAt,
                isActive: task.isActive,
                assigneeCanEdit: task.assigneeCanEdit,
                assigneeCanComplete: task.assigneeCanComplete,
                assigneeCanLeave: task.assigneeCanLeave
            )
            
            let _ = try await taskService.updateTask(taskToUpdate)
            
            // Update local tasks array
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index] = task
            }
            
            // Refresh related lists
            await loadMyTasks()
            await loadTaskStatistics()
            
            print("✅ TaskManager: Task updated successfully")
            return true
            
        } catch {
            print("❌ TaskManager: Error updating task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isUpdatingTask = false
    }
    
    /// Delete a task
    func deleteTask(_ task: TaskDetailed) async -> Bool {
        print("🔍 TaskManager: Deleting task: \(task.title)")
        isLoading = true
        errorMessage = nil
        
        do {
            try await taskService.deleteTask(id: task.id)
            
            // Remove from local arrays
            tasks.removeAll { $0.id == task.id }
            myTasks.removeAll { $0.id == task.id }
            overdueTasks.removeAll { $0.id == task.id }
            urgentTasks.removeAll { $0.id == task.id }
            
            await loadTaskStatistics()
            
            print("✅ TaskManager: Task deleted successfully")
            return true
            
        } catch {
            print("❌ TaskManager: Error deleting task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Assign task to user
    func assignTask(_ task: TaskDetailed, to userId: UUID) async -> Bool {
        print("🔍 TaskManager: Assigning task: \(task.title)")
        isUpdatingTask = true
        errorMessage = nil
        
        do {
            try await taskService.assignTask(taskId: task.id, to: userId)
            
            // Update local task
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].assignedTo = userId
                tasks[index].status = .active
            }
            
            await loadMyTasks()
            await loadTaskStatistics()
            
            print("✅ TaskManager: Task assigned successfully")
            return true
            
        } catch {
            print("❌ TaskManager: Error assigning task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isUpdatingTask = false
    }
    
    /// Complete a task
    func completeTask(_ task: TaskDetailed, hoursLogged: Double? = nil) async -> Bool {
        print("🔍 TaskManager: Completing task: \(task.title)")
        isUpdatingTask = true
        errorMessage = nil
        
        do {
            try await taskService.completeTask(id: task.id, hoursLogged: hoursLogged)
            
            // Update local task
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].status = .completed
                tasks[index].completedAt = Date()
                if let hoursLogged = hoursLogged {
                    tasks[index].actualHours = hoursLogged
                }
            }
            
            await loadMyTasks()
            await loadTaskStatistics()
            
            print("✅ TaskManager: Task completed successfully")
            return true
            
        } catch {
            print("❌ TaskManager: Error completing task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isUpdatingTask = false
    }

    /// Leave a task (unassign self)
    func leaveTask(_ task: TaskDetailed) async -> Bool {
        print("TaskManager: Leaving task: \(task.title)")
        isUpdatingTask = true
        errorMessage = nil
        do {
            try await taskService.unassignTask(taskId: task.id)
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
        print("🔍 TaskManager: Activating task: \(task.title)")
        isUpdatingTask = true
        errorMessage = nil
        do {
            try await taskService.setTaskStatus(taskId: task.id, status: .active)
            // Update local copies
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].status = .active
            }
            if let index = myTasks.firstIndex(where: { $0.id == task.id }) {
                myTasks[index].status = .active
            }
            await loadTaskStatistics()
            print("✅ TaskManager: Task activated successfully")
            return true
        } catch {
            print("❌ TaskManager: Error activating task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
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
        print("🔍 TaskManager: Refreshing all task data")
        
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
        
        print("✅ TaskManager: All task data refreshed")
    }
    
    /// Initialize task manager (call this when app loads)
    func initialize() async {
        print("🔍 TaskManager: Initializing")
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
    
    // Expose shared TaskService for use in views
    public static let taskService = TaskService.shared
    
    // Expose shared AuthManager for use in views
    public static let authManager = AuthManager.shared
} 