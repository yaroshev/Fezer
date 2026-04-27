import Foundation

// MARK: - Person-to-person connection (not org membership)

/// State of a **viewer ↔ profile user** link. Org/team access is separate.
enum UserConnectionState: Equatable, Sendable {
    /// No request; viewer can send one.
    case none
    /// Viewer sent a request; waiting on the other person.
    case pendingOutbound
    /// Other person sent a request to the viewer (inbox; resolve on Connections UI later).
    case pendingInbound
    /// Both accepted; social link only — does not grant org or project access.
    case connected
}
