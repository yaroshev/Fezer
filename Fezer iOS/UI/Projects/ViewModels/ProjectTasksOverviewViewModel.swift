import Foundation
import SwiftUI
import Combine

// MARK: - Project Tasks Overview ViewModel

@MainActor
final class ProjectTasksOverviewViewModel: ObservableObject {
    private let taskService = TaskService.shared
    private let store = Store.shared

    let projectId: UUID

    @Published var isLoading = false
    @Published var activeTasks: [TaskDetailed] = []
    @Published var overdueTasks: [TaskDetailed] = []
    @Published var upcomingTasks: [TaskDetailed] = []
    @Published var completedTasks: [TaskDetailed] = []
    @Published var errorMessage: String?

    var currentTasks: [TaskDetailed] {
        let merged = (overdueTasks + activeTasks).sorted { first, second in
            if first.isOverdue && !second.isOverdue { return true }
            if !first.isOverdue && second.isOverdue { return false }
            return (first.dueDate ?? Date.distantFuture) < (second.dueDate ?? Date.distantFuture)
        }
        return merged
    }

    var totalTaskCount: Int {
        activeTasks.count + overdueTasks.count + upcomingTasks.count + completedTasks.count
    }

    init(projectId: UUID) {
        self.projectId = projectId
    }

    func loadTasksData(showBlockingLoader: Bool = true, ensureTaskId: UUID? = nil) async {
        if showBlockingLoader { isLoading = true }
        errorMessage = nil

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadActiveTasks() }
            group.addTask { await self.loadOverdueTasks() }
            group.addTask { await self.loadUpcomingTasks() }
            group.addTask { await self.loadCompletedTasks() }
        }

        if let tid = ensureTaskId {
            await ensureTaskIfMissingFromLists(tid)
        }

        isLoading = false
    }

    func refreshTasksData() async {
        await loadTasksData(showBlockingLoader: false)
    }

    /// If list endpoints lag the insert, merge the row from `object(id:)`.
    private func ensureTaskIfMissingFromLists(_ taskId: UUID) async {
        let present = Set((activeTasks + overdueTasks + upcomingTasks + completedTasks).map(\.id))
        guard !present.contains(taskId) else { return }
        guard let o = try? await store.object(id: taskId), o.type == V2ObjectType.task.rawValue else { return }
        guard o.projectId == projectId else { return }
        let td = o.asTaskDetailed()
        activeTasks.removeAll { $0.id == taskId }
        overdueTasks.removeAll { $0.id == taskId }
        upcomingTasks.removeAll { $0.id == taskId }
        completedTasks.removeAll { $0.id == taskId }
        if td.status == .completed {
            completedTasks.insert(td, at: 0)
        } else if td.status == .upcoming {
            upcomingTasks.insert(td, at: 0)
        } else if td.isOverdue {
            overdueTasks.insert(td, at: 0)
        } else if td.status == .active {
            activeTasks.insert(td, at: 0)
        }
    }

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

    private func handleError(_ error: Error, context: String) {
        if errorMessage == nil {
            errorMessage = "Failed to load \(context): \(error.localizedDescription)"
        }
    }
}
