import SwiftUI

/// Home / Plan task status (single vocabulary), derived from **work session timeline** + terminal DB states:
/// - **Ready** — no successful work session start has ever been recorded on this task (`WorkSessionCoordinator.beginSession` → start comment).
/// - **Active** — at least one open work session (start without matching end), or local timer says you’re in session.
/// - **Paused** — at least one start has succeeded, every session is closed, nobody is in session now, not awaiting review.
/// - **Done** — task approved / completed (`completed`).
/// - **Waiting for review** — completion submitted, awaiting creator approval (`pending_completion_review`).
/// - **Cancelled** — cancelled workflow (`cancelled`).
@MainActor
enum HomePlanTaskStatusBadge {

    /// A successful start is the persisted “started work” comment (`isWorkSessionStartComment`).
    static func hasEverHadSuccessfulWorkSessionStart(events: [Evt]) -> Bool {
        events.contains { $0.isWorkSessionStartComment }
    }

    static func hasAnyoneActiveWorkSession(
        taskId: UUID,
        events: [Evt],
        currentUserId: UUID?
    ) -> Bool {
        if TaskWorkSessionStore.isLocalWorkSessionActiveOnDisk(for: taskId, currentUserId: currentUserId) {
            return true
        }
        return !PlanWorkSessionActivityBuilder.activeRowsOnly(from: events).isEmpty
    }

    static func presentation(
        task: Obj,
        events: [Evt],
        currentUserId: UUID?
    ) -> (label: String, icon: String, color: Color) {
        switch task.taskStatus {
        case .completed:
            return ("Done", "checkmark.circle.fill", .green)
        case .pendingCompletionReview:
            return ("Waiting for review", "person.crop.circle.badge.questionmark", .teal)
        case .cancelled:
            return ("Cancelled", "xmark.circle", .secondary)
        case .upcoming, .active, .onHold:
            if hasAnyoneActiveWorkSession(taskId: task.id, events: events, currentUserId: currentUserId) {
                return ("Active", "play.circle.fill", .blue)
            }
            if !hasEverHadSuccessfulWorkSessionStart(events: events) {
                return ("Ready", "circle", .secondary)
            }
            return ("Paused", "pause.circle.fill", .orange)
        }
    }

    static func label(task: Obj, events: [Evt], currentUserId: UUID?) -> String {
        presentation(task: task, events: events, currentUserId: currentUserId).label
    }
}
