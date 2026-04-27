import Foundation
import SwiftUI
import Combine

// MARK: - Tasks Screen ViewModel

@MainActor
final class TasksScreenViewModel: ObservableObject {

    // MARK: - Published

    @Published private(set) var tasks: [TaskDetailed] = []
    @Published private(set) var isLoading = false
    @Published var error: String?

    // MARK: - Dependencies

    private let store = Store.shared
    private let authManager = AuthManager.shared
    private let organizer = TaskOrganizer.shared
    private var didInitialLoad = false

    // MARK: - Load (single code path)

    /// - Parameter ensureTaskIds: After creating a task, pass its id so the list includes it even if the bulk query lags.
    func load(force: Bool = false, ensureTaskIds: [UUID] = []) async {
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
            let visible = try await store.visibleTasksEnsuring(
                userId: userId,
                includeCompleted: true,
                ensuringObjectIds: ensureTaskIds
            ).map { $0.asTaskDetailed() }
            tasks = visible.filter { $0.parentTaskId == nil }
        } catch is CancellationError {
            // ignore
        } catch {
            self.error = "Failed to load tasks: \(error.localizedDescription)"
        }
    }

    // MARK: - Filtered + organized access

    /// All tasks that have at least a startDate or dueDate — used by the calendar schedule view.
    var allScheduledTasks: [TaskDetailed] {
        tasks.filter { task in
            guard task.status != .completed && task.status != .cancelled else { return false }
            return task.startDate != nil || task.dueDate != nil
        }
    }

    func filtered(with state: TaskFilterState) -> [TaskDetailed] {
        organizer.filter(tasks, with: state, currentUserId: authManager.currentUser?.id)
    }

    func setTasks(_ tasks: [TaskDetailed]) {
        self.tasks = tasks
        didInitialLoad = true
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
