import Foundation
import Supabase
import Realtime

/// Subscribes to `api.object` rows where `type = task` so task lists stay in sync (insert/update/delete) across devices and after local mutations.
@MainActor
final class TaskRealtimeService {
    static let shared = TaskRealtimeService()

    private let supabase = SupabaseService.shared.supabaseClient
    private var channel: RealtimeChannelV2?
    private var listenTask: Task<Void, Never>?
    private var debounceTask: Task<Void, Never>?

    private init() {}

    func startListening(userId: UUID) {
        stopListening()
        Task { await subscribe(userId: userId) }
    }

    func stopListening() {
        debounceTask?.cancel()
        debounceTask = nil
        listenTask?.cancel()
        listenTask = nil
        if let ch = channel {
            Task { await supabase.removeChannel(ch) }
            channel = nil
        }
    }

    private func subscribe(userId: UUID) async {
        let typeFilter = RealtimePostgresFilter.eq("type", value: V2ObjectType.task.rawValue)
        let ch = supabase.channel("api-object-tasks-\(userId.uuidString)")
        channel = ch

        let changes = ch.postgresChange(
            AnyAction.self,
            schema: "api",
            table: "object",
            filter: typeFilter
        )

        try? await ch.subscribeWithError()

        listenTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await _ in changes {
                guard !Task.isCancelled else { break }
                self.scheduleDebouncedNotify()
            }
        }
    }

    private func scheduleDebouncedNotify() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor in
            // Coalesce rapid DB change events before notifying listeners.
            // 600ms gives in-flight requests from a prior mutation time to settle
            // before triggering the next round of subscriber refreshes.
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: NotificationNames.tasksRealtimeChanged, object: nil)
        }
    }
}
