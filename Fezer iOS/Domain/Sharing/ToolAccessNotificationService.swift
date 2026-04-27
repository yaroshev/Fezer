import Foundation
import Supabase
import Realtime
import UserNotifications

/// Subscribes to `api.notifications` via Realtime for in-app refresh.
/// Remote alerts are delivered by APNs (Edge Function on insert); this path avoids duplicate banners while the app is active by not scheduling local notifications here.
@MainActor
final class ToolAccessNotificationService {
    static let shared = ToolAccessNotificationService()

    private let supabase = SupabaseService.shared.supabaseClient
    private var channel: RealtimeChannelV2?
    private var listenTask: Task<Void, Never>?

    private init() {}

    /// Start listening for tool access notifications. Call when user is authenticated.
    func startListening(userId: UUID) {
        stopListening()

        Task {
            _ = await requestPermissionIfNeeded()
            await subscribeToNotifications(userId: userId)
        }
    }

    /// Stop listening. Call on sign out.
    func stopListening() {
        listenTask?.cancel()
        listenTask = nil
        if let ch = channel {
            Task { await supabase.removeChannel(ch) }
            channel = nil
        }
    }

    private func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else {
            return settings.authorizationStatus == .authorized
        }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        return granted
    }

    private func subscribeToNotifications(userId: UUID) async {
        let ch = supabase.channel("tool-access-notifications-\(userId.uuidString)")
        channel = ch

        let filter = RealtimePostgresFilter.eq("user_id", value: userId.uuidString)
        let insertions = ch.postgresChange(
            InsertAction.self,
            schema: "api",
            table: "notifications",
            filter: filter
        )

        try? await ch.subscribeWithError()

        listenTask = Task {
            for await action in insertions {
                guard !Task.isCancelled else { break }
                await handleInsert(action)
            }
        }
    }

    private func handleInsert(_ action: InsertAction) async {
        struct Row: Codable {
            let id: String
            let type: String?
            let related_id: String?
        }
        let decoder = JSONDecoder()
        guard let row = try? action.decodeRecord(as: Row.self, decoder: decoder) else { return }
        NotificationCenter.default.post(name: NotificationNames.notificationsFeedChanged, object: nil)
        if row.type == NotificationType.noteShared.rawValue {
            var userInfo: [String: Any] = [:]
            if let relatedId = row.related_id {
                userInfo["noteId"] = relatedId
            }
            NotificationCenter.default.post(
                name: NotificationNames.noteShareAccessChanged,
                object: nil,
                userInfo: userInfo
            )
        }
    }
}
