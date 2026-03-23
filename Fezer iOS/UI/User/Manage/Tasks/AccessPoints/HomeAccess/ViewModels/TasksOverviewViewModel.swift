import Foundation
import SwiftUI
import Combine

// MARK: - Home Access: Tasks Overview ViewModel
/// ViewModel for TasksOverviewSheet - Contains only tasks overview business logic
@MainActor
class TasksOverviewViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var myTasks: [TaskDetailed] = []
    @Published var overdueTasks: [TaskDetailed] = []
    @Published var urgentTasks: [TaskDetailed] = []
    @Published var errorMessage: String?
    @Published var myCompletedTasks: [TaskDetailed] = []
    @Published var sharedWithMe: [TaskDetailed] = [] // kept for header filter use later
    @Published var createdByMe: [TaskDetailed] = []
    
    // MARK: - Computed Properties
    var allTasksEmpty: Bool {
        myTasks.isEmpty && overdueTasks.isEmpty && urgentTasks.isEmpty
    }
    
    var totalTaskCount: Int {
        myTasks.count + overdueTasks.count + urgentTasks.count
    }
    
    /// Check if user can create tasks
    /// Phase 2 pivot: any authenticated user can create tasks
    var canCreateTasks: Bool {
        return authManager.currentUser != nil
    }
    
    // MARK: - Tasks Overview Data Loading
    func loadTasksData() async {
        print("🔍 TasksOverviewViewModel: Loading tasks on appear")
        isLoading = true
        errorMessage = nil
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadMyTasks() }
            group.addTask { await self.loadOverdueTasks() }
            group.addTask { await self.loadUrgentTasks() }
            group.addTask { await self.loadMyCompletedTasks() }
            group.addTask { await self.loadSharedWithMe() }
            group.addTask { await self.loadCreatedByMe() }
        }
        
        isLoading = false
        
        print("📊 TasksOverviewViewModel: Loaded data:")
        print("   - My Tasks: \(myTasks.count)")
        print("   - Overdue Tasks: \(overdueTasks.count)")
        print("   - Urgent Tasks: \(urgentTasks.count)")
        print("   - Completed Tasks: \(myCompletedTasks.count)")
        print("   - Shared With Me: \(sharedWithMe.count)")
        print("   - Created By Me: \(createdByMe.count)")
        
        if !overdueTasks.isEmpty {
            print("   - Overdue task titles: \(overdueTasks.map { $0.title })")
        }
    }
    
    func refreshTasksData() async {
        print("🔄 TasksOverviewViewModel: Manual refresh triggered")
        await loadTasksData()
    }

    func refreshSharedTasks() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let tasks = try await TaskShareService.shared.fetchSharedTasks(for: currentUser.id)
            sharedWithMe = tasks
        } catch {
            handleTaskLoadingError(error, taskType: "shared tasks")
        }
    }
    
    // MARK: - Private Loading Methods
    
    private func loadMyTasks() async {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            return
        }
        do {
            var visible = try await taskService.fetchVisibleTasks(
                for: currentUser.id,
                includeCompleted: false
            )
            let now = Date()
            for i in visible.indices {
                if visible[i].status == .upcoming, let start = visible[i].startDate, start <= now {
                    visible[i].status = .active
                    let taskId = visible[i].id
                    Task { try? await taskService.setTaskStatus(taskId: taskId, status: .active) }
                }
            }
            myTasks = visible
        } catch {
            print("❌ TasksOverviewViewModel: Error loading visible tasks: \(error)")
            handleTaskLoadingError(error, taskType: "visible tasks")
        }
    }
    
    private func loadOverdueTasks() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let visible = try await taskService.fetchVisibleTasks(for: currentUser.id, includeCompleted: false)
            overdueTasks = visible.filter { $0.isOverdue }
        } catch {
            print("❌ TasksOverviewViewModel: Error loading overdue tasks: \(error)")
            handleTaskLoadingError(error, taskType: "overdue tasks")
        }
    }
    
    private func loadUrgentTasks() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let visible = try await taskService.fetchVisibleTasks(for: currentUser.id, includeCompleted: false)
            urgentTasks = visible.filter { $0.priority == .urgent && $0.status != .completed }
        } catch {
            print("❌ TasksOverviewViewModel: Error loading urgent tasks: \(error)")
            handleTaskLoadingError(error, taskType: "urgent tasks")
        }
    }
    
    private func loadMyCompletedTasks() async {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            return
        }
        do {
            let completed = try await taskService.fetchTasks(
                assignedTo: currentUser.id,
                status: .completed,
                includeCompleted: true
            )
            myCompletedTasks = completed
        } catch {
            handleTaskLoadingError(error, taskType: "completed tasks")
        }
    }
    
    private func loadSharedWithMe() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let tasks = try await TaskShareService.shared.fetchSharedTasks(for: currentUser.id)
            sharedWithMe = tasks
        } catch {
            handleTaskLoadingError(error, taskType: "shared tasks")
        }
    }
    
    private func loadCreatedByMe() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let tasks = try await taskService.getTasksCreatedBy(userId: currentUser.id, includeCompleted: true)
            createdByMe = tasks
        } catch {
            handleTaskLoadingError(error, taskType: "created by me tasks")
        }
    }
    
    private func handleTaskLoadingError(_ error: Error, taskType: String) {
        if errorMessage == nil {
            errorMessage = "Failed to load \(taskType): \(error.localizedDescription)"
        }
    }
} 