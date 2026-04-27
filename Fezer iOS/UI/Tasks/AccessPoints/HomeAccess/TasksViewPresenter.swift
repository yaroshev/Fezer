import SwiftUI

// MARK: - LEGACY (global task list)
/// Coordinates presentation of `TasksView` as a full-screen overlay. Still used for Quick Actions, Map,
/// and in-app `onOpenTask` from Home — **not** for push/URL task open (that routes to Plan via `OrbViewModel`).
@MainActor
final class TasksViewPresenter: ObservableObject {
    @Published private(set) var isPresented: Bool = false
    /// Set by deep links / push notifications — TasksView consumes and navigates to this task.
    @Published var pendingTaskId: UUID?
    /// Consumed once when building `TaskDetailSheet` after `presentTask(..., openParticipantPermissions:)`.
    private var openParticipantPermissionsForNextDetail: Bool = false

    func present() {
        isPresented = true
    }

    func presentTask(id: UUID, openParticipantPermissions: Bool = false) {
        pendingTaskId = id
        openParticipantPermissionsForNextDetail = openParticipantPermissions
        isPresented = true
    }

    /// Read and clear — call when presenting `TaskDetailSheet` from `navigatingTask`.
    func consumeOpenParticipantPermissionsForNextDetail() -> Bool {
        let v = openParticipantPermissionsForNextDetail
        openParticipantPermissionsForNextDetail = false
        return v
    }

    func dismiss() {
        isPresented = false
        pendingTaskId = nil
        openParticipantPermissionsForNextDetail = false
    }
}
