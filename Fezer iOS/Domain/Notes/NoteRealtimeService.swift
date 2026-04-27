import Foundation
import Realtime
import Supabase

/// Subscribes to synced note object changes so archived/deleted shared notes disappear across devices.
@MainActor
final class NoteRealtimeService {
    static let shared = NoteRealtimeService()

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
        if let channel {
            Task { await supabase.removeChannel(channel) }
            self.channel = nil
        }
    }

    private func subscribe(userId: UUID) async {
        let typeFilter = RealtimePostgresFilter.eq("type", value: V2ObjectType.note.rawValue)
        let channel = supabase.channel("api-object-notes-\(userId.uuidString)")
        self.channel = channel

        let changes = channel.postgresChange(
            AnyAction.self,
            schema: "api",
            table: "object",
            filter: typeFilter
        )

        try? await channel.subscribeWithError()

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
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: NotificationNames.notesRealtimeChanged, object: nil)
        }
    }
}
