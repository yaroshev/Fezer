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