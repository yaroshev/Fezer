import Foundation
import SwiftUI
import Combine

// MARK: - Project Access: Project Tasks ViewModel
/// ViewModel for project-specific task management
/// Contains only project-related task business logic
@MainActor
class ProjectTasksViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let store = Store.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Published Properties
    @Published var tasks: [TaskDetailed] = []
    @Published var taskCategories: [TaskCategory] = []
    @Published var taskStatistics: TaskStats?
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
        debugLog("🔍 ProjectTasksViewModel: Loading tasks")
        isLoading = true
        errorMessage = nil
        
        do {
            let assignedTo = showOnlyMyTasks ? authManager.currentUser?.id : nil
            let statuses: [V2ObjectStatus]? = selectedStatus.map { s in
                [V2ObjectStatus(rawValue: s.rawValue) ?? .upcoming]
            }
            let priorities: [FezerTaskPriority]? = selectedPriority.map { [$0] }

            var objs: [Obj]
            if let pid = selectedProject {
                objs = try await store.objectsForProject(pid, type: .task)
            } else {
                objs = try await store.objects(type: .task, excludeArchived: true, limit: 500)
            }
            if let uid = assignedTo {
                objs = objs.filter { $0.assignedTo == uid }
            }
            if let ss = statuses {
                let raw = Set(ss.map(\.rawValue))
                objs = objs.filter { raw.contains($0.status) }
            }
            if let pp = priorities {
                let raw = Set(pp.map(\.rawValue))
                objs = objs.filter { raw.contains($0.priority ?? "") }
            }
            if let cid = selectedCategory {
                objs = objs.filter { $0.categoryId == cid }
            }
            if !includeCompleted {
                objs = objs.filter { $0.status != V2ObjectStatus.completed.rawValue }
            }
            let fetchedTasks = objs.map { $0.asTaskDetailed() }

            tasks = fetchedTasks
            await filterTasks()
            
            debugLog("✅ ProjectTasksViewModel: Loaded \(tasks.count) tasks")
        } catch {
            debugLog("❌ ProjectTasksViewModel: Error loading tasks: \(error)")
            handleError(error, context: "loading tasks")
        }
        
        isLoading = false
    }
    
    /// Load task categories
    func loadTaskCategories() async {
        debugLog("🔍 ProjectTasksViewModel: Loading task categories")
        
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
            debugLog("✅ ProjectTasksViewModel: Loaded \(taskCategories.count) task categories")
        } catch {
            debugLog("❌ ProjectTasksViewModel: Error loading task categories: \(error)")
            handleError(error, context: "loading task categories")
        }
    }
    
    /// Load task statistics for project
    func loadTaskStatistics() async {
        debugLog("🔍 ProjectTasksViewModel: Loading task statistics")
        
        do {
            let statistics = try await TaskEngine.statistics(createdBy: nil, projectId: selectedProject)
            taskStatistics = statistics
            debugLog("✅ ProjectTasksViewModel: Loaded task statistics")
        } catch {
            debugLog("❌ ProjectTasksViewModel: Error loading task statistics: \(error)")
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
            guard let actorId = authManager.currentUser?.id else { return }
            let v2 = V2ObjectStatus(rawValue: status.rawValue) ?? .upcoming
            try await store.setTaskStatus(task.id, status: v2, by: actorId)
            await refreshTasks()
            
            debugLog("✅ ProjectTasksViewModel: Updated task status to \(status)")
        } catch {
            debugLog("❌ ProjectTasksViewModel: Error updating task status: \(error)")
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