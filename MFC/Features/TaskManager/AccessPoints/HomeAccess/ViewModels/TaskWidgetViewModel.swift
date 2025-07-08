import Foundation
import SwiftUI
import Combine

// MARK: - Home Access: Task Widget ViewModel
/// ViewModel for TaskWidget - Contains only widget-related business logic
@MainActor
class TaskWidgetViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    private let notificationService = NotificationService.shared
    
    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var unreadTaskCount = 0
    @Published var myTasks: [TaskDetailed] = []
    
    // MARK: - Computed Properties for Widget State
    var hasActiveTasks: Bool {
        return !myTasks.isEmpty
    }
    
    var hasUnreadTasks: Bool {
        return unreadTaskCount > 0
    }
    
    var taskCount: Int {
        return myTasks.count
    }
    
    var taskCountText: String {
        let count = taskCount
        let taskWord = count == 1 ? "task" : "tasks"
        return "\(count) active \(taskWord)"
    }
    
    // MARK: - Widget Data Loading
    func loadTaskData() async {
        isLoading = true
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadMyTasks() }
            group.addTask { await self.loadUnreadTaskNotifications() }
        }
        
        isLoading = false
    }
    
    private func loadMyTasks() async {
        guard let currentUser = authManager.currentUser else { return }
        
        do {
            let fetchedTasks = try await taskService.getMyAvailableTasks(
                userId: currentUser.id,
                includeCompleted: false
            )
            myTasks = fetchedTasks
        } catch {
            print("❌ TaskWidgetViewModel: Error loading my tasks: \(error)")
        }
    }
    
    private func loadUnreadTaskNotifications() async {
        guard let currentUser = authManager.currentUser else { return }
        
        do {
            let notifications = try await notificationService.fetchUnreadNotifications(for: currentUser.id)
            let taskNotifications = notifications.filter { $0.type == .taskAssigned || $0.type == .taskUpdated }
            unreadTaskCount = taskNotifications.count
        } catch {
            print("❌ TaskWidgetViewModel: Error loading unread notifications: \(error)")
        }
    }
    
    func markAllTaskNotificationsAsRead() async {
        guard let currentUser = authManager.currentUser else { return }
        
        do {
            // Mark all task notifications as read for all tasks
            let taskIds = myTasks.map { $0.id }
            for taskId in taskIds {
                try await notificationService.markTaskNotificationsAsRead(taskId: taskId, for: currentUser.id)
            }
            unreadTaskCount = 0
        } catch {
            print("❌ TaskWidgetViewModel: Error marking notifications as read: \(error)")
        }
    }
} 