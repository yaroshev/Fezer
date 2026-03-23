import Foundation
import SwiftUI
import Combine

// MARK: - Project Access: Project Tasks ViewModel
/// ViewModel for project-specific task management
/// Contains only project-related task business logic
@MainActor
class ProjectTasksViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Published Properties
    @Published var tasks: [TaskDetailed] = []
    @Published var taskCategories: [TaskCategory] = []
    @Published var taskStatistics: TaskStatistics?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingError = false
    
    // MARK: - Filters
    @Published var selectedProject: UUID?
    @Published var selectedCategory: UUID?
    @Published var selectedStatus: FezerTaskStatus?
    @Published var selectedPriority: FezerTaskPriority?
    @Published var includeCompleted = false
    @Published var showOnlyMyTasks = false
    @Published var searchText = ""
    
    private var cancellables = Set<AnyCancellable>()
    
    init() {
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
    
    // MARK: - Project Task Loading
    
    /// Load tasks for a specific project
    func loadProjectTasks(projectId: UUID) async {
        selectedProject = projectId
        await loadTasks()
    }
    
    /// Load all tasks with current filters
    func loadTasks() async {
        print("🔍 ProjectTasksViewModel: Loading tasks")
        isLoading = true
        errorMessage = nil
        
        do {
            let assignedTo = showOnlyMyTasks ? authManager.currentUser?.id : nil
            
            let fetchedTasks = try await taskService.fetchTasks(
                projectId: selectedProject,
                assignedTo: assignedTo,
                status: selectedStatus,
                priority: selectedPriority,
                categoryId: selectedCategory,
                includeCompleted: includeCompleted
            )
            
            tasks = fetchedTasks
            await filterTasks()
            
            print("✅ ProjectTasksViewModel: Loaded \(tasks.count) tasks")
        } catch {
            print("❌ ProjectTasksViewModel: Error loading tasks: \(error)")
            handleError(error, context: "loading tasks")
        }
        
        isLoading = false
    }
    
    /// Load task categories
    func loadTaskCategories() async {
        print("🔍 ProjectTasksViewModel: Loading task categories")
        
        do {
            let categories = try await taskService.fetchTaskCategories()
            taskCategories = categories
            print("✅ ProjectTasksViewModel: Loaded \(categories.count) task categories")
        } catch {
            print("❌ ProjectTasksViewModel: Error loading task categories: \(error)")
            handleError(error, context: "loading task categories")
        }
    }
    
    /// Load task statistics for project
    func loadTaskStatistics() async {
        print("🔍 ProjectTasksViewModel: Loading task statistics")
        
        do {
            let statistics = try await taskService.getTaskStatistics(for: selectedProject)
            taskStatistics = statistics
            print("✅ ProjectTasksViewModel: Loaded task statistics")
        } catch {
            print("❌ ProjectTasksViewModel: Error loading task statistics: \(error)")
            // Don't show error for statistics as it's not critical
        }
    }
    
    // MARK: - Task Filtering
    
    private func filterTasks() async {
        guard !searchText.isEmpty else { return }
        
        // Filter tasks based on search text
        let filtered = tasks.filter { task in
            task.title.localizedCaseInsensitiveContains(searchText) ||
            task.description?.localizedCaseInsensitiveContains(searchText) == true ||
            task.categoryName?.localizedCaseInsensitiveContains(searchText) == true
        }
        
        tasks = filtered
    }
    
    // MARK: - Filter Management
    
    func clearFilters() {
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
    
    func applyFilters() {
        Task {
            await loadTasks()
        }
    }
    
    // MARK: - Task Actions
    
    func refreshTasks() async {
        await loadTasks()
    }
    
    func updateTaskStatus(_ task: TaskDetailed, to status: FezerTaskStatus) async {
        do {
            let fezerTask = FezerTask(
                id: task.id,
                title: task.title,
                description: task.description,
                categoryId: task.categoryId,
                projectId: task.projectId,
                priority: task.priority,
                status: status,
                assignedTo: task.assignedTo,
                assignedTeams: [], // Would need to be populated from task data
                createdBy: task.createdBy,
                dueDate: task.dueDate,
                completedAt: status == .completed ? Date() : nil,
                estimatedHours: task.estimatedHours,
                actualHours: task.actualHours,
                location: task.location,
                safetyRequirements: task.safetyRequirements,
                materialsNeeded: task.materialsNeeded,
                dependencies: task.dependencies,
                createdAt: task.createdAt,
                updatedAt: Date(),
                isActive: task.isActive
            )
            
            _ = try await taskService.updateTask(fezerTask)
            await refreshTasks()
            
            print("✅ ProjectTasksViewModel: Updated task status to \(status)")
        } catch {
            print("❌ ProjectTasksViewModel: Error updating task status: \(error)")
            handleError(error, context: "updating task status")
        }
    }
    
    // MARK: - Computed Properties
    
    var filteredTasksCount: Int {
        tasks.count
    }
    
    var hasActiveFilters: Bool {
        selectedCategory != nil ||
        selectedStatus != nil ||
        selectedPriority != nil ||
        showOnlyMyTasks ||
        !searchText.isEmpty
    }
    
    // MARK: - Error Handling
    
    private func handleError(_ error: Error, context: String) {
        let message = "Error \(context): \(error.localizedDescription)"
        errorMessage = message
        showingError = true
    }
    
    func clearError() {
        errorMessage = nil
        showingError = false
    }
} 