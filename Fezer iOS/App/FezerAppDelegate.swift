//
//  FezerAppDelegate.swift
//  Fezer
//

import UIKit
import UserNotifications

/// Handles APNs registration, foreground presentation, and tap delivery (payload forwarded via `NotificationNames.remoteNotificationOpened`).
final class FezerAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private static let pendingDeepLinkLock = NSLock()
    private static var pendingDeepLinkResults: [FezerDeepLinkResult] = []

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in
            await PushTokenSyncService.shared.syncDeviceTokenToAuth(deviceToken)
        }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        debugLog("FezerAppDelegate: APNs registration failed: \(error.localizedDescription)")
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let result = Self.deepLinkResult(from: userInfo) {
            Self.enqueuePendingDeepLink(result)
            NotificationCenter.default.post(
                name: NotificationNames.remoteNotificationOpened,
                object: nil,
                userInfo: ["deepLink": result]
            )
        }
        completionHandler()
    }

    static func consumePendingDeepLinks() -> [FezerDeepLinkResult] {
        pendingDeepLinkLock.lock()
        defer { pendingDeepLinkLock.unlock() }
        let results = pendingDeepLinkResults
        pendingDeepLinkResults.removeAll()
        return results
    }

    static func discardPendingDeepLink(_ result: FezerDeepLinkResult) {
        pendingDeepLinkLock.lock()
        defer { pendingDeepLinkLock.unlock() }
        pendingDeepLinkResults.removeAll { $0 == result }
    }

    private static func enqueuePendingDeepLink(_ result: FezerDeepLinkResult) {
        pendingDeepLinkLock.lock()
        defer { pendingDeepLinkLock.unlock() }
        pendingDeepLinkResults.append(result)
    }

    /// Maps APNs `fezer` payload to a `FezerDeepLinkResult` for in-app navigation.
    static func deepLinkResult(from userInfo: [AnyHashable: Any]) -> FezerDeepLinkResult? {
        guard let fezer = userInfo["fezer"] as? [String: Any] else { return nil }
        let type = fezer["type"] as? String ?? ""
        let relatedId = fezer["related_id"] as? String

        switch type {
        case NotificationType.taskPermissionChangeRequest.rawValue:
            if let idStr = relatedId, let id = UUID(uuidString: idStr) {
                return .task(id: id, openParticipantPermissions: true)
            }
        case NotificationType.noteShared.rawValue:
            if let idStr = relatedId, let id = UUID(uuidString: idStr) {
                return .note(id: id)
            }
        case _ where NotificationType.taskActionLifecycleDeepLinkDefaultRawValues.contains(type):
            if let idStr = relatedId, let id = UUID(uuidString: idStr) {
                return .task(id: id, openParticipantPermissions: false)
            }
        default:
            break
        }
        return nil
    }
}
