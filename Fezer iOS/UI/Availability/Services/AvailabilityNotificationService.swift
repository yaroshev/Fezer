import Foundation
import UserNotifications

class AvailabilityNotificationService {
    static let shared = AvailabilityNotificationService()
    private init() {}
    
    func scheduleBiWeeklyReminder() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            self.createReminder()
        }
    }
    
    private func createReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Update Availability"
        content.body = "Tap to submit your availability for the next 2 weeks."
        content.sound = .default
        
        // Trigger every second Monday at 09:00 AM
        var dateComponents = DateComponents()
        dateComponents.weekday = 2 // Monday
        dateComponents.hour = 9
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        
        let request = UNNotificationRequest(
            identifier: "availability.biweekly.reminder",
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                debugLog("AvailabilityNotificationService: Failed to schedule reminder - \(error.localizedDescription)")
            }
        }
    }
} 