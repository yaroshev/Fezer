import Foundation
import SwiftUI
import Combine

// MARK: - Home Access: Tasks Overview ViewModel

@MainActor
class TasksOverviewViewModel: ObservableObject {

    private let store = Store.shared
    private let authManager = AuthManager.shared

    @Published var isLoading = false
    @Published var myTasks: [TaskDetailed] = []
    @Published var overdueTasks: [TaskDetailed] = []
    @Published var urgentTasks: [TaskDetailed] = []
    @Published var errorMessage: String?
    @Published var myCompletedTasks: [TaskDetailed] = []
    @Published var sharedWithMe: [TaskDetailed] = []
    @Published var createdByMe: [TaskDetailed] = []

    var allTasksEmpty: Bool {
        myTasks.isEmpty && overdueTasks.isEmpty && urgentTasks.isEmpty
    }

    var totalTaskCount: Int {
        myTasks.count + overdueTasks.count + urgentTasks.count
    }

    var canCreateTasks: Bool {
        authManager.currentUser != nil
    }

    /// One list query + derived buckets + shared edges. Optional `ensureTaskIds` after create so the row cannot disappear.
    func loadTasksData(showBlockingLoader: Bool = true, ensureTaskIds: [UUID] = []) async {
        if showBlockingLoader { isLoading = true }
        errorMessage = nil
        defer { isLoading = false }

        guard let userId = authManager.currentUser?.id else {
            errorMessage = "User not authenticated"
            return
        }

        do {
            async let raw = store.visibleTasksEnsuring(
                userId: userId,
                includeCompleted: true,
                ensuringObjectIds: ensureTaskIds
            )
            async let sharedIdsAsync = fetchSharedWithMeTaskIds(userId: userId)
            let (objs, sharedIds) = try await (raw, sharedIdsAsync)

            let detailed = objs.map { $0.asTaskDetailed() }

            myTasks = detailed.filter { $0.status != .completed }
            overdueTasks = detailed.filter(\.isOverdue)
            urgentTasks = detailed.filter { $0.priority == .urgent && $0.status != .completed }
            myCompletedTasks = detailed.filter { $0.status == .completed }
            createdByMe = detailed.filter { $0.createdBy == userId }
            sharedWithMe = detailed.filter { sharedIds.contains($0.id) }
        } catch {
            handleTaskLoadingError(error, taskType: "tasks")
        }
    }

    func refreshTasksData() async {
        await loadTasksData(showBlockingLoader: false)
    }

    /// Ids of tasks where this user is a participant via `granted_access` (used to label “Shared with me” without a second object fetch).
    private func fetchSharedWithMeTaskIds(userId: UUID) async throws -> Set<UUID> {
        let edges = try await store.edges(
            subjectId: userId,
            predicate: .grantedAccess,
            activeOnly: true
        )
        return Set(edges.map(\.targetId))
    }

    func refreshSharedTasks() async {
        guard let currentUser = authManager.currentUser else { return }
        do {
            let ids = try await fetchSharedWithMeTaskIds(userId: currentUser.id)
            sharedWithMe = myTasks.filter { ids.contains($0.id) }
                + myCompletedTasks.filter { ids.contains($0.id) }
        } catch {
            handleTaskLoadingError(error, taskType: "shared tasks")
        }
    }

    private func handleTaskLoadingError(_ error: Error, taskType: String) {
        if errorMessage == nil {
            errorMessage = "Failed to load \(taskType): \(error.localizedDescription)"
        }
    }
}
