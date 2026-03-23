import Foundation
import Supabase
import Realtime
import UserNotifications

/// Subscribes to tool access (swap) request notifications via Realtime and shows local push when received.
@MainActor
final class ToolAccessNotificationService: ObservableObject {
    static let shared = ToolAccessNotificationService()

    private let supabase = SupabaseService.shared.supabaseClient
    private var channel: RealtimeChannelV2?
    private var listenTask: Task<Void, Never>?

    private init() {}

    /// Start listening for tool access notifications. Call when user is authenticated.
    func startListening(userId: UUID) {
        stopListening()

        Task {
            await requestPermissionIfNeeded()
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

        await ch.subscribe()

        listenTask = Task {
            for await action in insertions {
                guard !Task.isCancelled else { break }
                await handleInsert(action)
            }
        }
    }

    private func handleInsert(_ action: InsertAction) async {
        struct NotificationRecord: Codable {
            let type: String
            let title: String
            let message: String
            let related_id: String?
        }
        let decoder = JSONDecoder()
        guard let record = try? action.decodeRecord(as: NotificationRecord.self, decoder: decoder) else { return }

        // Only push for tool access requests (swap requests)
        let toolTypes: Set<String> = ["swap_request", "tool_shared", "tool_access_granted"]
        guard toolTypes.contains(record.type) else { return }

        let content = UNMutableNotificationContent()
        content.title = record.title
        content.body = record.message
        content.sound = .default
        content.categoryIdentifier = "TOOL_ACCESS"
        if let relatedId = record.related_id {
            content.userInfo = ["related_id": relatedId]
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "tool-access-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)
    }
}
