import Foundation
import Supabase

// MARK: - Notification Service
class NotificationService: ObservableObject {
    static let shared = NotificationService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Fetch Notifications
    
    /// Fetch all notifications for a user
    func fetchNotifications(for userId: UUID) async throws -> [Notification] {
        print("NotificationService: Fetching notifications for user: \(userId)")
        
        let query = supabase.from("notifications")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
        
        do {
            let response = try await query.execute()
            let notificationResponses = try JSONDecoder().decode([NotificationResponse].self, from: response.data)
            
            let notifications = notificationResponses.compactMap { $0.toNotification() }
            print("NotificationService: Successfully fetched \(notifications.count) notifications")
            return notifications
        } catch {
            print("NotificationService: Error fetching notifications: \(error)")
            throw NotificationError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch unread notifications for a user
    func fetchUnreadNotifications(for userId: UUID) async throws -> [Notification] {
        print("NotificationService: Fetching unread notifications for user: \(userId)")
        
        let query = supabase.from("notifications")
            .select()
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
            .order("created_at", ascending: false)
        
        do {
            let response = try await query.execute()
            let notificationResponses = try JSONDecoder().decode([NotificationResponse].self, from: response.data)
            
            let notifications = notificationResponses.compactMap { $0.toNotification() }
            print("NotificationService: Successfully fetched \(notifications.count) unread notifications")
            return notifications
        } catch {
            print("NotificationService: Error fetching unread notifications: \(error)")
            throw NotificationError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Mark as Read
    
    /// Mark a notification as read
    func markAsRead(_ notification: Notification) async throws -> Notification {
        print("NotificationService: Marking notification as read: \(notification.id)")
        
        let notificationUpdate = NotificationUpdate(isRead: true)
        
        let query = try supabase.from("notifications")
            .update(notificationUpdate)
            .eq("id", value: notification.id.uuidString)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let notificationResponse = try JSONDecoder().decode(NotificationResponse.self, from: response.data)
            
            guard let updatedNotification = notificationResponse.toNotification() else {
                throw NotificationError.invalidData
            }
            
            print("NotificationService: Successfully marked notification as read")
            return updatedNotification
        } catch {
            print("NotificationService: Error marking notification as read: \(error)")
            throw NotificationError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Mark all notifications as read for a user
    func markAllAsRead(for userId: UUID) async throws {
        print("NotificationService: Marking all notifications as read for user: \(userId)")
        
        let notificationUpdate = NotificationUpdate(isRead: true)
        
        let query = try supabase.from("notifications")
            .update(notificationUpdate)
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
        
        do {
            _ = try await query.execute()
            print("NotificationService: Successfully marked all notifications as read")
        } catch {
            print("NotificationService: Error marking all notifications as read: \(error)")
            throw NotificationError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Task Notifications
    
    /// Mark all task-related notifications as read for a specific task
    func markTaskNotificationsAsRead(taskId: UUID, for userId: UUID) async throws {
        print("NotificationService: Marking task notifications as read for task: \(taskId)")
        
        let notificationUpdate = NotificationUpdate(isRead: true)
        
        let query = try supabase.from("notifications")
            .update(notificationUpdate)
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
            .like("data->>'task_id'", value: taskId.uuidString)
            .or("type.eq.task_assigned,type.eq.task_completed,type.eq.task_updated,type.eq.task_comment")
        
        do {
            _ = try await query.execute()
            print("NotificationService: Successfully marked task notifications as read")
        } catch {
            print("NotificationService: Error marking task notifications as read: \(error)")
            throw NotificationError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Create Notification
    
    /// Create a new notification
    func createNotification(_ notification: Notification) async throws -> Notification {
        print("NotificationService: Creating notification: \(notification.title)")
        
        let notificationInsert = NotificationInsert(from: notification)
        
        let query = try supabase.from("notifications")
            .insert(notificationInsert)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let notificationResponse = try JSONDecoder().decode(NotificationResponse.self, from: response.data)
            
            guard let newNotification = notificationResponse.toNotification() else {
                throw NotificationError.invalidData
            }
            
            print("NotificationService: Successfully created notification: \(newNotification.id)")
            return newNotification
        } catch {
            print("NotificationService: Error creating notification: \(error)")
            throw NotificationError.createFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Get Unread Count
    
    /// Get count of unread notifications
    func getUnreadCount(for userId: UUID) async throws -> Int {
        print("NotificationService: Getting unread count for user: \(userId)")
        
        let query = supabase.from("notifications")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString)
            .eq("is_read", value: false)
        
        do {
            let response = try await query.execute()
            let count = response.count ?? 0
            print("NotificationService: User has \(count) unread notifications")
            return count
        } catch {
            print("NotificationService: Error getting unread count: \(error)")
            throw NotificationError.fetchFailed(error.localizedDescription)
        }
    }
}

// MARK: - Notification Errors
enum NotificationError: LocalizedError {
    case fetchFailed(String)
    case createFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case invalidData
    
    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch notifications: \(message)"
        case .createFailed(let message):
            return "Failed to create notification: \(message)"
        case .updateFailed(let message):
            return "Failed to update notification: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete notification: \(message)"
        case .invalidData:
            return "Invalid notification data"
        }
    }
} 