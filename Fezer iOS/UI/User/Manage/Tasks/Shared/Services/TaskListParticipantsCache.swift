import Foundation
import SwiftUI

// MARK: - Row snapshot (max 4 avatars on task cards)

struct TaskRowParticipantSnapshot: Identifiable, Hashable {
    var id: UUID { userId }
    let userId: UUID
    let avatarUrl: String?
    let displayName: String

    var initials: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ").filter { !$0.isEmpty }
        if parts.count >= 2 {
            let a = parts[0].prefix(1)
            let b = parts[1].prefix(1)
            return String(a + b).uppercased()
        }
        if trimmed.count >= 2 {
            return String(trimmed.prefix(2)).uppercased()
        }
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(1)).uppercased()
    }
}

// MARK: - Network load (off MainActor)

enum TaskListParticipantsLoader {
    static func loadParticipants(for task: TaskDetailed) async -> [TaskRowParticipantSnapshot] {
        do {
            let collabs = try await TaskShareService.shared.fetchCollaboratorsForTask(taskId: task.id)
            var ids: Set<UUID> = [task.createdBy]
            if let a = task.assignedTo { ids.insert(a) }
            collabs.forEach { ids.insert($0.userId) }

            let usersById = try await fetchUsers(Array(ids))
            var built: [TaskRowParticipantSnapshot] = []
            var seen: Set<UUID> = []

            if let user = usersById[task.createdBy] {
                seen.insert(user.id)
                built.append(TaskRowParticipantSnapshot(userId: user.id, avatarUrl: user.fullAvatarUrl, displayName: user.displayName))
            }
            if let assigneeId = task.assignedTo,
               assigneeId != task.createdBy,
               let user = usersById[assigneeId],
               !seen.contains(user.id) {
                seen.insert(user.id)
                built.append(TaskRowParticipantSnapshot(userId: user.id, avatarUrl: user.fullAvatarUrl, displayName: user.displayName))
            }
            for collab in collabs {
                guard let user = usersById[collab.userId], !seen.contains(user.id) else { continue }
                seen.insert(user.id)
                built.append(TaskRowParticipantSnapshot(userId: user.id, avatarUrl: user.fullAvatarUrl, displayName: user.displayName))
            }
            return Array(built.prefix(4))
        } catch {
            return []
        }
    }

    private static func fetchUsers(_ ids: [UUID]) async throws -> [UUID: User] {
        var map: [UUID: User] = [:]
        try await withThrowingTaskGroup(of: (UUID, User?).self) { group in
            for id in Set(ids) {
                group.addTask {
                    let user = try? await SupabaseService.shared.fetchUserById(userId: id.uuidString)
                    return (id, user)
                }
            }
            for try await (id, user) in group {
                if let u = user { map[id] = u }
            }
        }
        return map
    }
}

// MARK: - Cache

@MainActor
final class TaskListParticipantsCache: ObservableObject {
    @Published private(set) var avatarsByTaskId: [UUID: [TaskRowParticipantSnapshot]] = [:]

    func clear() {
        avatarsByTaskId = [:]
    }

    func prefetch(for tasks: [TaskDetailed]) async {
        let missing = tasks.filter { avatarsByTaskId[$0.id] == nil }
        guard !missing.isEmpty else { return }

        let results = await withTaskGroup(
            of: (UUID, [TaskRowParticipantSnapshot]).self,
            returning: [(UUID, [TaskRowParticipantSnapshot])].self
        ) { group in
            for task in missing {
                group.addTask {
                    let snaps = await TaskListParticipantsLoader.loadParticipants(for: task)
                    return (task.id, snaps)
                }
            }
            var acc: [(UUID, [TaskRowParticipantSnapshot])] = []
            for await pair in group {
                acc.append(pair)
            }
            return acc
        }

        for (id, snaps) in results {
            avatarsByTaskId[id] = snaps
        }
    }
}
