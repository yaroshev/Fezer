import Foundation
import SwiftUI

/// Publishes the in-progress work session (timer + stop) for the orb strip and other surfaces.
/// Sessions are **per signed-in user** — another assignee working the same task does not show Stop on this device
/// until *this* user starts their own session.
///
/// Persistence is **per (task, user)** so multiple collaborators can each have an in-flight session on the same task
/// (e.g. same device with account switching, or without one user’s blob overwriting another’s).
@MainActor
final class TaskWorkSessionStore: ObservableObject {
    static let shared = TaskWorkSessionStore()

    @Published private(set) var activeTaskId: UUID?
    @Published private(set) var sessionStartedAt: Date?
    @Published private(set) var activeSessionNumber: Int = 0
    /// Owner of the persisted in-flight session (`fezer.session.*` payload).
    @Published private(set) var activeSessionUserId: UUID?

    private struct ResolvedDiskSession: Equatable {
        var activeTaskId: UUID?
        var sessionStartedAt: Date?
        var activeSessionNumber: Int = 0
        var activeSessionUserId: UUID?

        static let empty = ResolvedDiskSession(
            activeTaskId: nil,
            sessionStartedAt: nil,
            activeSessionNumber: 0,
            activeSessionUserId: nil
        )

        func isLocalWorkSessionActive(for taskId: UUID, currentUserId: UUID?) -> Bool {
            guard let me = currentUserId,
                  activeTaskId == taskId,
                  sessionStartedAt != nil,
                  activeSessionUserId == me
            else { return false }
            return true
        }
    }

    private init() {
        applyDiskState(Self.readDiskStateResolved())
    }

    /// `true` when **this user** has an active local timer for the task (not merely because the task is `.active` on the server).
    func isLocalWorkSessionActive(for taskId: UUID, currentUserId: UUID?) -> Bool {
        guard let me = currentUserId,
              activeTaskId == taskId,
              sessionStartedAt != nil,
              activeSessionUserId == me
        else { return false }
        return true
    }

    /// Reads UserDefaults for the current account without mutating ``ObservableObject`` state.
    /// Use this from SwiftUI `body` / synchronous layout when you need disk truth without triggering
    /// “Publishing changes from within view updates”.
    static func readDiskState() -> (
        activeTaskId: UUID?,
        sessionStartedAt: Date?,
        activeSessionNumber: Int,
        activeSessionUserId: UUID?
    ) {
        let resolved = readDiskStateResolved()
        return (resolved.activeTaskId, resolved.sessionStartedAt, resolved.activeSessionNumber, resolved.activeSessionUserId)
    }

    /// Same as ``readDiskState()`` with a convenience predicate matching ``isLocalWorkSessionActive(for:currentUserId:)``.
    static func isLocalWorkSessionActiveOnDisk(for taskId: UUID, currentUserId: UUID?) -> Bool {
        readDiskStateResolved().isLocalWorkSessionActive(for: taskId, currentUserId: currentUserId)
    }

    /// Reads per-user active-work pointer + `fezer.session.{task}.{user}`, with migration from legacy flat keys.
    /// - Note: Do not call from SwiftUI `body` when the current user is nil / disk is empty — that would publish
    ///   during layout. Prefer ``isLocalWorkSessionActiveOnDisk(for:currentUserId:)`` / ``readDiskState()`` instead.
    func publishFromDisk() {
        applyDiskState(Self.readDiskStateResolved())
    }

    private func applyDiskState(_ state: ResolvedDiskSession) {
        activeTaskId = state.activeTaskId
        sessionStartedAt = state.sessionStartedAt
        activeSessionNumber = state.activeSessionNumber
        activeSessionUserId = state.activeSessionUserId
    }

    /// Clears persisted work-session keys — call on sign-out so the next account never inherits another user’s timer.
    func clearAllPersistedWorkSessionState() {
        let ud = UserDefaults.standard
        ud.removeObject(forKey: Self.legacyActiveWorkKey)
        for key in ud.dictionaryRepresentation().keys where key.hasPrefix("fezer.activeWork.") {
            ud.removeObject(forKey: key)
        }
        for key in ud.dictionaryRepresentation().keys where key.hasPrefix("fezer.session.") {
            ud.removeObject(forKey: key)
        }
        applyDiskState(.empty)
    }

    // MARK: - Keys

    /// Legacy: one active task per device (`fezer.activeWork.taskId`).
    static let legacyActiveWorkKey = "fezer.activeWork.taskId"

    static func activeWorkKey(for userId: UUID) -> String {
        "fezer.activeWork.\(userId.uuidString).taskId"
    }

    /// Per-user blob so two assignees on the same task never overwrite each other’s in-flight session.
    static func sessionKey(for taskId: UUID, userId: UUID) -> String {
        "fezer.session.\(taskId.uuidString).\(userId.uuidString)"
    }

    static func removePersistedSession(for taskId: UUID, userId: UUID, userDefaults ud: UserDefaults) {
        ud.removeObject(forKey: sessionKey(for: taskId, userId: userId))
        if ud.string(forKey: activeWorkKey(for: userId)) == taskId.uuidString {
            ud.removeObject(forKey: activeWorkKey(for: userId))
        }
    }

    // MARK: - Disk resolution (no @Published writes)

    private static func readDiskStateResolved() -> ResolvedDiskSession {
        let ud = UserDefaults.standard
        migrateLegacySessionLayoutIfNeeded(userDefaults: ud)

        guard let me = AuthManager.shared.currentUser?.id else {
            return .empty
        }

        migrateLegacyGlobalActiveWorkPointerIfNeeded(userDefaults: ud)

        if let idStr = ud.string(forKey: Self.activeWorkKey(for: me)),
           let tid = UUID(uuidString: idStr) {
            if let state = sessionStateIfValid(taskId: tid, userId: me, userDefaults: ud) {
                return state
            }
        }

        // Recovery: any valid per-user session row for this account (e.g. pointer missing after crash).
        let prefix = "fezer.session."
        for key in ud.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            guard let (taskId, userId) = Self.parseScopedSessionKey(key), userId == me else { continue }
            if let state = sessionStateIfValid(taskId: taskId, userId: me, userDefaults: ud) {
                return state
            }
        }

        return .empty
    }

    private static func sessionStateIfValid(taskId: UUID, userId: UUID, userDefaults ud: UserDefaults) -> ResolvedDiskSession? {
        guard let data = ud.dictionary(forKey: sessionKey(for: taskId, userId: userId)),
              let startTs = data["startedAt"] as? TimeInterval,
              let num = data["sessionNumber"] as? Int else {
            return nil
        }

        if let uidStr = data["userId"] as? String, let owner = UUID(uuidString: uidStr) {
            guard owner == userId else { return nil }
            return ResolvedDiskSession(
                activeTaskId: taskId,
                sessionStartedAt: Date(timeIntervalSince1970: startTs),
                activeSessionNumber: num,
                activeSessionUserId: owner
            )
        } else {
            // Legacy payloads inside a scoped key should not happen; drop corrupt row.
            removePersistedSession(for: taskId, userId: userId, userDefaults: ud)
            return nil
        }
    }

    // MARK: - Legacy migration

    /// `fezer.session.{taskId}` (single UUID) — pre multi-user-safe layout.
    private static func isLegacyFlatSessionKey(_ key: String) -> Bool {
        guard key.hasPrefix("fezer.session.") else { return false }
        let rest = String(key.dropFirst("fezer.session.".count))
        return rest.count == 36 && UUID(uuidString: rest) != nil
    }

    /// Parses `fezer.session.{taskUUID}.{userUUID}`.
    private static func parseScopedSessionKey(_ key: String) -> (UUID, UUID)? {
        guard key.hasPrefix("fezer.session.") else { return nil }
        let rest = String(key.dropFirst("fezer.session.".count))
        // Two UUIDs joined by a single dot between them (each UUID has internal hyphens only).
        guard rest.count > 37,
              rest[rest.index(rest.startIndex, offsetBy: 36)] == "."
        else { return nil }
        let taskPart = String(rest.prefix(36))
        let userPart = String(rest.dropFirst(37))
        guard let taskId = UUID(uuidString: taskPart),
              let userId = UUID(uuidString: userPart) else { return nil }
        return (taskId, userId)
    }

    /// Moves legacy `fezer.session.{task}` → `fezer.session.{task}.{user}` once.
    private static func migrateLegacySessionLayoutIfNeeded(userDefaults ud: UserDefaults) {
        let flag = "fezer.session.layout_scoped_v1"
        guard !ud.bool(forKey: flag) else { return }

        let flatKeys = ud.dictionaryRepresentation().keys.filter { isLegacyFlatSessionKey($0) }
        for key in flatKeys {
            guard let rest = key.split(separator: ".").last, rest.count == 36,
                  let taskId = UUID(uuidString: String(rest)) else { continue }
            guard let data = ud.dictionary(forKey: key) else {
                ud.removeObject(forKey: key)
                continue
            }
            if let uidStr = data["userId"] as? String, let owner = UUID(uuidString: uidStr) {
                let newKey = sessionKey(for: taskId, userId: owner)
                if ud.object(forKey: newKey) == nil {
                    ud.set(data, forKey: newKey)
                }
            }
            // Drop orphan legacy rows without userId — they cannot be attributed safely.
            ud.removeObject(forKey: key)
        }

        ud.set(true, forKey: flag)
    }

    /// Splits legacy global `fezer.activeWork.taskId` into per-user pointers when possible.
    private static func migrateLegacyGlobalActiveWorkPointerIfNeeded(userDefaults ud: UserDefaults) {
        guard let tidStr = ud.string(forKey: legacyActiveWorkKey),
              let tid = UUID(uuidString: tidStr) else { return }

        for key in ud.dictionaryRepresentation().keys where key.hasPrefix("fezer.session.") {
            guard let (taskId, userId) = parseScopedSessionKey(key), taskId == tid else { continue }
            guard ud.dictionary(forKey: key) != nil else { continue }
            ud.set(tidStr, forKey: activeWorkKey(for: userId))
        }

        ud.removeObject(forKey: legacyActiveWorkKey)
    }
}
