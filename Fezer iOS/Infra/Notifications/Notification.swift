import Foundation

// MARK: - Notification Model
struct Notification: Identifiable, Codable {
    let id: UUID
    let userId: UUID
    let title: String
    let message: String
    let type: NotificationType
    let relatedId: String?
    var isRead: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        userId: UUID,
        title: String,
        message: String,
        type: NotificationType,
        relatedId: String? = nil,
        isRead: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.title = title
        self.message = message
        self.type = type
        self.relatedId = relatedId
        self.isRead = isRead
        self.createdAt = createdAt
    }
}
// MARK: - NotificationType
enum NotificationType: String, Codable, CaseIterable {
    case swapRequest = "swap_request"
    case swapResponse = "swap_response"
    case toolReminder = "tool_reminder"
    case systemAlert = "system_alert"
    case accessRequest = "access_request"
    /// Another user sent a person-to-person connection request (`api.event` type `connection_request`).
    case connectionRequest = "connection_request"
    case taskAssigned = "task_assigned"
    /// Checklist row (`api.object` type `checklist_item`) — `meta.assigned_to` set to you.
    case checklistItemAssigned = "checklist_item_assigned"
    /// Tool row — `meta.assigned_to` set to you.
    case toolAssigned = "tool_assigned"
    case taskDueReminder = "task_due_reminder"
    case taskCompleted = "task_completed"
    case taskOverdue = "task_overdue"
    case taskUpdated = "task_updated"
    case taskComment = "task_comment"
    case accessApproved = "access_approved"
    case accessDenied = "access_denied"
    case teamInvite = "team_invite"
    case projectAssigned = "project_assigned"
    case toolDamaged = "tool_damaged"
    case toolReportedLost = "tool_reported_lost"
    case companyInviteAccepted = "company_invite_accepted"
    case joinRequestApproved = "join_request_approved"
    case joinRequestDenied = "join_request_denied"
    case joinRequestReceived = "join_request_received"
    case toolShared = "tool_shared"
    case toolAccessGranted = "tool_access_granted"
    /// Chat — other participant sent a message (`api.notifications` from `notify_chat_participants_on_message.sql`).
    case chatMessage = "chat_message"
    /// Someone asked to join as a collaborator; `data.requester_id` identifies them.
    case taskParticipationRequest = "task_participation_request"
    /// Participant asked the task creator for permission changes; `data.request_kinds` is comma-separated (`can_edit`, `can_leave`, `can_invite`); `request_kind` is the first for backward compatibility.
    case taskPermissionChangeRequest = "task_permission_change_request"
    /// Non-creator marked task complete; creator must confirm (`pending_completion_review`).
    case taskCompletionReviewRequest = "task_completion_review_request"
    /// Someone shared a synced note with you (`related_id` = note `api.object` id).
    case noteShared = "note_shared"

    private var info: (String, String, String) {
        switch self {
        case .swapRequest: return ("Swap Request", "arrow.triangle.swap", "orange")
        case .swapResponse: return ("Swap Response", "checkmark.circle", "green")
        case .toolReminder: return ("Tool Reminder", "clock", "blue")
        case .systemAlert: return ("System Alert", "exclamationmark.triangle", "red")
        case .accessRequest: return ("Access Request", "person.badge.plus", "purple")
        case .connectionRequest: return ("Connection request", "person.crop.circle.badge.plus", "teal")
        case .taskAssigned: return ("Task Assigned", "checkmark.square", "blue")
        case .checklistItemAssigned: return ("Checklist assigned", "checklist", "blue")
        case .toolAssigned: return ("Tool assigned", "wrench.and.screwdriver", "orange")
        case .taskDueReminder: return ("Task Due Soon", "clock.badge.exclamationmark", "orange")
        case .taskCompleted: return ("Task Completed", "checkmark.circle.fill", "green")
        case .taskOverdue: return ("Task Overdue", "exclamationmark.octagon.fill", "red")
        case .taskUpdated: return ("Task Updated", "arrow.triangle.2.circlepath", "purple")
        case .taskComment: return ("Task Comment", "text.bubble", "teal")
        case .accessApproved: return ("Access Approved", "checkmark.shield", "green")
        case .accessDenied: return ("Access Denied", "xmark.shield", "red")
        case .teamInvite: return ("Team Invite", "person.2", "indigo")
        case .projectAssigned: return ("Project Assigned", "folder.badge.plus", "pink")
        case .toolDamaged: return ("Tool Damaged", "wrench.and.screwdriver", "orange")
        case .toolReportedLost: return ("Tool Reported Lost", "exclamationmark.triangle", "red")
        case .companyInviteAccepted: return ("Invitation Accepted", "person.badge.checkmark", "green")
        case .joinRequestApproved: return ("Join Request Approved", "checkmark.circle.fill", "green")
        case .joinRequestDenied: return ("Join Request Denied", "xmark.circle.fill", "red")
        case .joinRequestReceived: return ("Join Request", "person.badge.plus", "blue")
        case .toolShared: return ("Tool Shared", "square.and.arrow.up", "indigo")
        case .toolAccessGranted: return ("Tool Access Granted", "lock.open.fill", "green")
        case .chatMessage: return ("Message", "bubble.left.and.bubble.right", "indigo")
        case .taskParticipationRequest: return ("Join request", "person.badge.plus", "blue")
        case .taskPermissionChangeRequest: return ("Permission request", "bell.badge", "teal")
        case .taskCompletionReviewRequest: return ("Confirm completion", "checkmark.seal", "green")
        case .noteShared: return ("Note shared", "note.text", "indigo")
        }
    }

    var displayName: String { info.0 }
    var iconName: String { info.1 }
    var color: String { info.2 }
}

// MARK: - Task action lifecycle

extension NotificationType {
    /// Types we treat as **task-centric** for mark-read, widget unread, and push navigation where `related_id` is the **task** id.
    ///
    /// **How this maps to product language**
    /// - **Task messages (timeline)** — `task_comment` (`notify_task_comment.sql` on `api.event` `type = comment`). Includes normal comments **and** the “started work” session line (`WorkSessionCoordinator.beginSession` → `addTaskComment`), so “started by” surfaces as a comment notification, not a separate type.
    /// - **Task chat (DM thread)** — `chat_message` (`notify_chat_participants_on_message.sql`). `related_id` is the **chat** id, not the task id — excluded here; deep link must resolve chat → task (not implemented in `FezerDeepLinkResult` yet).
    /// - **Submitted for review** — `task_completion_review_request` (`Store.submitTaskCompletionForCreatorReview` / non-creator completion).
    /// - **Ended work session** — no `api.notifications` row from SQL today; session end is `hours_logged` (+ comments) on the task timeline only. A future server trigger could add e.g. `task_work_session_ended` and a `NotificationType` case.
    static let taskActionLifecycleTypes: [NotificationType] = [
        .taskAssigned,
        .checklistItemAssigned,
        .taskDueReminder,
        .taskCompleted,
        .taskOverdue,
        .taskUpdated,
        .taskComment,
        .taskParticipationRequest,
        .taskPermissionChangeRequest,
        .taskCompletionReviewRequest,
    ]

    /// Push `fezer.type` values that open **Task** detail; assumes `related_id` is a **task** UUID. Excludes `task_permission_change_request` (opens participant-permissions). Excludes `chat_message` (see `taskActionLifecycleTypes` doc).
    static var taskActionLifecycleDeepLinkDefaultRawValues: Set<String> {
        Set(taskActionLifecycleTypes.filter { $0 != .taskPermissionChangeRequest }.map(\.rawValue))
    }
}

// MARK: - Database mapping (api.notifications)

struct NotificationResponse: Codable {
    let id: String
    let user_id: String
    let title: String
    let message: String
    let type: String
    let related_id: String?
    let is_read: Bool
    let created_at: String

    func toNotification() -> Notification? {
        guard let id = UUID(uuidString: self.id),
              let userId = UUID(uuidString: user_id),
              let type = NotificationType(rawValue: type),
              let createdAt = ISO8601DateFormatter().date(from: created_at) else {
            return nil
        }

        return Notification(
            id: id,
            userId: userId,
            title: title,
            message: message,
            type: type,
            relatedId: related_id?.isEmpty == true ? nil : related_id,
            isRead: is_read,
            createdAt: createdAt
        )
    }
}

struct NotificationUpdate: Codable {
    let is_read: Bool?

    init(isRead: Bool? = nil) {
        self.is_read = isRead
    }
}
