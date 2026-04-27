//
//  FezerDeepLinkRouter.swift
//  Fezer
//

import Foundation

enum FezerDeepLinkResult: Equatable {
    case companyJoin(token: String)
    case invite(token: String)
    /// `openParticipantPermissions`: creator opened a task-permission request notification — show Who / permissions immediately.
    case task(id: UUID, openParticipantPermissions: Bool)
    /// Open Home clipboard on the synced page for this `api.object` note id.
    case note(id: UUID)
    case toolScan(code: String)
}

enum FezerDeepLinkRouter {
    static func parse(_ url: URL) -> FezerDeepLinkResult? {
        if let token = extractCompanyJoinToken(from: url) {
            return .companyJoin(token: token)
        }
        if let token = extractInviteToken(from: url) {
            return .invite(token: token)
        }
        if let id = extractTaskId(from: url) {
            return .task(id: id, openParticipantPermissions: false)
        }
        if let id = extractNoteId(from: url) {
            return .note(id: id)
        }
        if let code = QRCodeService.extractCode(from: url) {
            return .toolScan(code: code)
        }
        return nil
    }

    private static func extractCompanyJoinToken(from url: URL) -> String? {
        if url.scheme?.hasPrefix("me.fezer") == true, url.host == "join" {
            return url.pathComponents.filter { $0 != "/" }.first
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let idx = parts.firstIndex(of: "join"), parts.indices.contains(idx + 1) {
                return parts[idx + 1]
            }
        }
        return nil
    }

    private static func extractInviteToken(from url: URL) -> String? {
        if url.scheme?.hasPrefix("me.fezer") == true {
            if url.host == "invite" {
                let parts = url.pathComponents.filter { $0 != "/" }
                return parts.first
            }
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let inviteIdx = parts.firstIndex(of: "invite"), parts.indices.contains(inviteIdx + 1) {
                return parts[inviteIdx + 1]
            }
            if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
               let token = items.first(where: { $0.name == "token" })?.value, !token.isEmpty {
                return token
            }
        }
        return nil
    }

    private static func extractTaskId(from url: URL) -> UUID? {
        if url.scheme?.hasPrefix("me.fezer") == true {
            if url.host == "tasks" {
                let parts = url.pathComponents.filter { $0 != "/" }
                return parts.first.flatMap { UUID(uuidString: $0) }
            }
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let idx = parts.firstIndex(of: "tasks"), parts.indices.contains(idx + 1) {
                return UUID(uuidString: parts[idx + 1])
            }
        }
        return nil
    }

    private static func extractNoteId(from url: URL) -> UUID? {
        if url.scheme?.hasPrefix("me.fezer") == true, url.host == "note" {
            let last = url.lastPathComponent
            if !last.isEmpty, last != "/", let u = UUID(uuidString: last) { return u }
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let idx = parts.firstIndex(of: "note"), parts.indices.contains(idx + 1) {
                return UUID(uuidString: parts[idx + 1])
            }
        }
        return nil
    }
}
