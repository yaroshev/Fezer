import Foundation
import SwiftUI
import Combine

// MARK: - Project Tasks Overview ViewModel
/// Provides task data breakdown for a single project with sections: current, upcoming, history.
@MainActor
final class ProjectTasksOverviewViewModel: ObservableObject {
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared

    // MARK: - Input
    let projectId: UUID

    // MARK: - Published State
    @Published var isLoading = false
    @Published var activeTasks: [TaskDetailed] = []
    @Published var overdueTasks: [TaskDetailed] = []
    @Published var upcomingTasks: [TaskDetailed] = []
    @Published var completedTasks: [TaskDetailed] = []
    @Published var errorMessage: String?

    // MARK: - Derived Metrics
    var currentTasks: [TaskDetailed] {
        // Current = active + overdue sorted by priority/due date
        let merged = (overdueTasks + activeTasks).sorted { first, second in
            // Overdue first
            if first.isOverdue && !second.isOverdue { return true }
            if !first.isOverdue && second.isOverdue { return false }
            // Then due date
            return (first.dueDate ?? Date.distantFuture) < (second.dueDate ?? Date.distantFuture)
        }
        return merged
    }

    var totalTaskCount: Int {
        activeTasks.count + overdueTasks.count + upcomingTasks.count + completedTasks.count
    }

    // MARK: - Init
    init(projectId: UUID) {
        self.projectId = projectId
    }

    // MARK: - Data Loading
    func loadTasksData() async {
        print("🔍 ProjectTasksOverviewViewModel: Loading tasks for project \(projectId)")
        isLoading = true
        errorMessage = nil

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadActiveTasks() }
            group.addTask { await self.loadOverdueTasks() }
            group.addTask { await self.loadUpcomingTasks() }
            group.addTask { await self.loadCompletedTasks() }
        }

        isLoading = false
        print("📊 ProjectTasksOverviewViewModel: Loaded tasks. Total: \(totalTaskCount)")
    }

    func refreshTasksData() async {
        await loadTasksData()
    }

    // MARK: - Private Loaders
    private func loadActiveTasks() async {
        do {
            activeTasks = try await taskService.getTasksByStatus(.active, projectId: projectId)
        } catch {
            handleError(error, context: "active tasks")
        }
    }

    private func loadOverdueTasks() async {
        do {
            overdueTasks = try await taskService.getOverdueTasks(projectId: projectId)
        } catch {
            handleError(error, context: "overdue tasks")
        }
    }

    private func loadUpcomingTasks() async {
        do {
            upcomingTasks = try await taskService.getTasksByStatus(.upcoming, projectId: projectId)
        } catch {
            handleError(error, context: "upcoming tasks")
        }
    }

    private func loadCompletedTasks() async {
        do {
            completedTasks = try await taskService.getTasksByStatus(.completed, projectId: projectId)
        } catch {
            handleError(error, context: "completed tasks")
        }
    }

    // MARK: - Error Handling
    private func handleError(_ error: Error, context: String) {
        print("❌ ProjectTasksOverviewViewModel: Error loading \(context): \(error)")
        if errorMessage == nil {
            errorMessage = "Failed to load \(context): \(error.localizedDescription)"
        }
    }
} 