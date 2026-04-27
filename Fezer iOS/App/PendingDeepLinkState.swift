//
//  PendingDeepLinkState.swift
//  Fezer
//

import Combine
import Foundation

@MainActor
final class PendingDeepLinkState: ObservableObject {
    private static let inviteKey = "pendingInviteToken"
    private static let taskKey = "pendingTaskId"
    private static let taskOpenPermsKey = "pendingTaskOpenParticipantPermissions"
    private static let companyJoinKey = "pendingCompanyJoinToken"
    private static let toolScanKey = "pendingToolScanCode"
    private static let noteKey = "pendingNoteId"

    private let defaults = UserDefaults.standard

    @Published private(set) var pendingInviteToken: String?
    @Published private(set) var pendingTaskId: UUID?
    /// When true, `TaskDetailSheet` opens participant permissions (Who) for the pending task.
    @Published private(set) var pendingTaskOpenParticipantPermissions: Bool = false
    /// Opens Home → Clipboard on the page for this `api.object` note id.
    @Published private(set) var pendingNoteId: UUID?
    @Published private(set) var pendingCompanyJoinToken: String?

    func restoreFromUserDefaults() {
        if let s = defaults.string(forKey: Self.inviteKey), !s.isEmpty {
            pendingInviteToken = s
        }
        if let s = defaults.string(forKey: Self.taskKey), let id = UUID(uuidString: s) {
            pendingTaskId = id
            pendingTaskOpenParticipantPermissions = defaults.bool(forKey: Self.taskOpenPermsKey)
        }
        if let s = defaults.string(forKey: Self.noteKey), let id = UUID(uuidString: s) {
            pendingNoteId = id
        }
        if let s = defaults.string(forKey: Self.companyJoinKey), !s.isEmpty {
            pendingCompanyJoinToken = s
        }
    }

    func clearInvite() {
        pendingInviteToken = nil
        defaults.removeObject(forKey: Self.inviteKey)
    }

    func clearTask() {
        pendingTaskId = nil
        pendingTaskOpenParticipantPermissions = false
        defaults.removeObject(forKey: Self.taskKey)
        defaults.removeObject(forKey: Self.taskOpenPermsKey)
    }

    func clearNote() {
        pendingNoteId = nil
        defaults.removeObject(forKey: Self.noteKey)
    }

    func clearCompanyJoin() {
        pendingCompanyJoinToken = nil
        defaults.removeObject(forKey: Self.companyJoinKey)
    }

    func apply(_ result: FezerDeepLinkResult, currentUser: User?, scanCoordinator: ScanDeepLinkCoordinator) {
        switch result {
        case .companyJoin(let token):
            pendingCompanyJoinToken = token
            defaults.set(token, forKey: Self.companyJoinKey)
        case .invite(let token):
            pendingInviteToken = token
            defaults.set(token, forKey: Self.inviteKey)
        case .task(let id, let openParticipantPermissions):
            pendingTaskId = id
            pendingTaskOpenParticipantPermissions = openParticipantPermissions
            defaults.set(id.uuidString, forKey: Self.taskKey)
            defaults.set(openParticipantPermissions, forKey: Self.taskOpenPermsKey)
        case .note(let id):
            pendingNoteId = id
            defaults.set(id.uuidString, forKey: Self.noteKey)
        case .toolScan(let code):
            defaults.set(code, forKey: Self.toolScanKey)
            if currentUser != nil {
                scanCoordinator.presentScanner(withCode: code)
            }
        }
    }

    func consumePendingToolScanIfLoggedIn(currentUser: User?, scanCoordinator: ScanDeepLinkCoordinator) {
        guard let saved = defaults.string(forKey: Self.toolScanKey), !saved.isEmpty, currentUser != nil else { return }
        defaults.removeObject(forKey: Self.toolScanKey)
        scanCoordinator.presentScanner(withCode: saved)
    }
}
