import Foundation
import UserNotifications

/// Schedules local notifications for tool inspection reminders.
final class InspectionReminderService {
    static let shared = InspectionReminderService()
    private init() {}

    static let notificationPrefix = "tool_inspection."

    /// Request notification permission if not already granted.
    func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus != .authorized else { return true }
        let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        return granted ?? false
    }

    /// Schedule a reminder for a tool inspection.
    /// - Parameters:
    ///   - inspectionId: The inspection ID
    ///   - toolId: The tool ID
    ///   - toolName: Display name for the notification
    ///   - dueDate: When the inspection is due
    /// - Returns: The reminder identifier for storage
    @discardableResult
    func scheduleReminder(inspectionId: UUID, toolId: UUID, toolName: String, dueDate: Date) async -> String {
        guard await requestPermissionIfNeeded() else { return "" }
        let identifier = Self.notificationPrefix + inspectionId.uuidString
        let content = UNMutableNotificationContent()
        content.title = "Inspection Due"
        content.body = "Time to inspect \(toolName)"
        content.sound = .default
        content.categoryIdentifier = "TOOL_INSPECTION"
        content.userInfo = [
            "inspection_id": inspectionId.uuidString,
            "tool_id": toolId.uuidString
        ]
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return identifier
        } catch {
            #if DEBUG
            print("[InspectionReminderService] schedule failed: \(error.localizedDescription)")
            #endif
            return ""
        }
    }

    /// Cancel a scheduled reminder.
    func cancelReminder(identifier: String) {
        let fullId = identifier.hasPrefix(Self.notificationPrefix) ? identifier : Self.notificationPrefix + identifier
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [fullId])
    }

    /// Cancel all inspection reminders (e.g. on logout).
    func cancelAllInspectionReminders() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.filter { $0.identifier.hasPrefix(Self.notificationPrefix) }.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
