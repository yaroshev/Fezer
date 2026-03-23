import Foundation
import SwiftUI
import Combine

// MARK: - Tasks Screen ViewModel (pagination + unified loading)

@MainActor
final class TasksScreenViewModel: ObservableObject {

    // MARK: - Published

    @Published private(set) var tasks: [TaskDetailed] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var hasMore = true
    @Published var error: String?

    // MARK: - Dependencies

    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    private let organizer = TaskOrganizer.shared
    private var didInitialLoad = false

    // MARK: - Load (full refresh)

    func load(force: Bool = false) async {
        guard !isLoading || force else { return }
        guard force || !didInitialLoad else { return }
        isLoading = true
        error = nil
        defer { isLoading = false; didInitialLoad = true }

        guard let userId = authManager.currentUser?.id else {
            error = "Not authenticated"
            return
        }

        do {
            var visible = try await taskService.fetchVisibleTasks(
                for: userId,
                includeCompleted: true
            )
            let now = Date()
            for i in visible.indices {
                if visible[i].status == .upcoming, let start = visible[i].startDate, start <= now {
                    visible[i].status = .active
                    let taskId = visible[i].id
                    Task { try? await taskService.setTaskStatus(taskId: taskId, status: .active) }
                }
            }
            tasks = visible.filter { $0.parentTaskId == nil }
            hasMore = false
        } catch is CancellationError {
            // ignore
        } catch {
            self.error = "Failed to load tasks: \(error.localizedDescription)"
        }
    }

    // MARK: - Filtered + organized access

    func filtered(with state: TaskFilterState) -> [TaskDetailed] {
        organizer.filter(tasks, with: state, currentUserId: authManager.currentUser?.id)
    }

    func organized(with state: TaskFilterState) -> [TaskGroup] {
        let filtered = filtered(with: state)
        return organizer.organize(filtered, by: state.organizationMode, currentUserId: authManager.currentUser?.id)
    }

    func stats(with state: TaskFilterState) -> TaskStats {
        organizer.stats(from: filtered(with: state))
    }

    // MARK: - Optimistic inserts

    func insertOptimistic(_ task: TaskDetailed) {
        tasks.insert(task, at: 0)
    }

    func insertOptimistic(_ newTasks: [TaskDetailed]) {
        tasks.insert(contentsOf: newTasks, at: 0)
    }

    func setTasks(_ tasks: [TaskDetailed]) {
        self.tasks = tasks
        didInitialLoad = true
    }

    func removeTask(id: UUID) {
        tasks.removeAll { $0.id == id }
    }

    func removeTasks(ids: Set<UUID>) {
        tasks.removeAll { ids.contains($0.id) }
    }

    func updateTask(_ task: TaskDetailed) {
        if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[idx] = task
        }
    }
}
