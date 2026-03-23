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

// MARK: - NotificationType Enum
enum NotificationType: String, Codable, CaseIterable {
    case swapRequest = "swap_request"
    case swapResponse = "swap_response"
    case toolReminder = "tool_reminder"
    case systemAlert = "system_alert"
    case accessRequest = "access_request"
    case taskAssigned = "task_assigned"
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
    
    var displayName: String {
        switch self {
        case .swapRequest:
            return "Swap Request"
        case .swapResponse:
            return "Swap Response"
        case .toolReminder:
            return "Tool Reminder"
        case .systemAlert:
            return "System Alert"
        case .accessRequest:
            return "Access Request"
        case .taskAssigned:
            return "Task Assigned"
        case .taskDueReminder:
            return "Task Due Soon"
        case .taskCompleted:
            return "Task Completed"
        case .taskOverdue:
            return "Task Overdue"
        case .taskUpdated:
            return "Task Updated"
        case .taskComment:
            return "Task Comment"
        case .accessApproved:
            return "Access Approved"
        case .accessDenied:
            return "Access Denied"
        case .teamInvite:
            return "Team Invite"
        case .projectAssigned:
            return "Project Assigned"
        case .toolDamaged:
            return "Tool Damaged"
        case .toolReportedLost:
            return "Tool Reported Lost"
        case .companyInviteAccepted:
            return "Invitation Accepted"
        case .joinRequestApproved:
            return "Join Request Approved"
        case .joinRequestDenied:
            return "Join Request Denied"
        case .joinRequestReceived:
            return "Join Request"
        case .toolShared:
            return "Tool Shared"
        case .toolAccessGranted:
            return "Tool Access Granted"
        }
    }
    
    var iconName: String {
        switch self {
        case .swapRequest:
            return "arrow.triangle.swap"
        case .swapResponse:
            return "checkmark.circle"
        case .toolReminder:
            return "clock"
        case .systemAlert:
            return "exclamationmark.triangle"
        case .accessRequest:
            return "person.badge.plus"
        case .taskAssigned:
            return "checkmark.square"
        case .taskDueReminder:
            return "clock.badge.exclamationmark"
        case .taskCompleted:
            return "checkmark.circle.fill"
        case .taskOverdue:
            return "exclamationmark.octagon.fill"
        case .taskUpdated:
            return "arrow.triangle.2.circlepath"
        case .taskComment:
            return "text.bubble"
        case .accessApproved:
            return "checkmark.shield"
        case .accessDenied:
            return "xmark.shield"
        case .teamInvite:
            return "person.2"
        case .projectAssigned:
            return "folder.badge.plus"
        case .toolDamaged:
            return "wrench.and.screwdriver"
        case .toolReportedLost:
            return "exclamationmark.triangle"
        case .companyInviteAccepted:
            return "person.badge.checkmark"
        case .joinRequestApproved:
            return "checkmark.circle.fill"
        case .joinRequestDenied:
            return "xmark.circle.fill"
        case .joinRequestReceived:
            return "person.badge.plus"
        case .toolShared:
            return "square.and.arrow.up"
        case .toolAccessGranted:
            return "lock.open.fill"
        }
    }
    
    var color: String {
        switch self {
        case .swapRequest:
            return "orange"
        case .swapResponse:
            return "green"
        case .toolReminder:
            return "blue"
        case .systemAlert:
            return "red"
        case .accessRequest:
            return "purple"
        case .taskAssigned:
            return "blue"
        case .taskDueReminder:
            return "orange"
        case .taskCompleted:
            return "green"
        case .taskOverdue:
            return "red"
        case .taskUpdated:
            return "purple"
        case .taskComment:
            return "teal"
        case .accessApproved:
            return "green"
        case .accessDenied:
            return "red"
        case .teamInvite:
            return "indigo"
        case .projectAssigned:
            return "pink"
        case .toolDamaged:
            return "orange"
        case .toolReportedLost:
            return "red"
        case .companyInviteAccepted:
            return "green"
        case .joinRequestApproved:
            return "green"
        case .joinRequestDenied:
            return "red"
        case .joinRequestReceived:
            return "blue"
        case .toolShared:
            return "indigo"
        case .toolAccessGranted:
            return "green"
        }
    }
}

// MARK: - Database Response Models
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

// MARK: - Database Insert/Update Models
struct NotificationInsert: Codable {
    let id: String
    let user_id: String
    let title: String
    let message: String
    let type: String
    let related_id: String?
    let is_read: Bool
    let created_at: String
    
    init(from notification: Notification) {
        self.id = notification.id.uuidString
        self.user_id = notification.userId.uuidString
        self.title = notification.title
        self.message = notification.message
        self.type = notification.type.rawValue
        self.related_id = notification.relatedId
        self.is_read = notification.isRead
        self.created_at = ISO8601DateFormatter().string(from: notification.createdAt)
    }
}

struct NotificationUpdate: Codable {
    let is_read: Bool?
    
    init(isRead: Bool? = nil) {
        self.is_read = isRead
    }
} 