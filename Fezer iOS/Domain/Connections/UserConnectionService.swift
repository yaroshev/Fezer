import Foundation

/// Resolves and records **person-to-person** connection intent.
///
/// Sends `api.event` type `connection_request` (see `notify_connection_request_on_event.sql` → `api.notifications` → push).
@MainActor
final class UserConnectionService {
    static let shared = UserConnectionService()

    private var outgoingPending: [UUID: Set<UUID>] = [:]
    private var mutualConnected: [UUID: Set<UUID>] = [:]

    private init() {}

    func connectionState(viewerId: UUID, profileUserId: UUID) -> UserConnectionState {
        if mutualConnected[viewerId]?.contains(profileUserId) == true {
            return .connected
        }
        if outgoingPending[viewerId]?.contains(profileUserId) == true {
            return .pendingOutbound
        }
        // Inbound: other → viewer (stub until Store-backed inbox exists)
        if outgoingPending[profileUserId]?.contains(viewerId) == true {
            return .pendingInbound
        }
        return .none
    }

    /// Sends a connection request from the signed-in user to `profileUserId`.
    /// Inserts `api.event` (`connection_request`); DB trigger notifies the recipient.
    func sendConnectionRequest(from viewerId: UUID, to profileUserId: UUID) async throws {
        guard viewerId != profileUserId else { return }
        guard let orgId = try await Store.shared.memberships(userId: viewerId).first?.orgId else {
            throw ConnectionRequestError.noOrgMembership
        }

        let event = EventRecord(
            objectId: viewerId,
            orgId: orgId,
            type: .connectionRequest,
            actorId: viewerId,
            payload: [
                "recipient_user_id": .string(profileUserId.uuidString),
                "status": .string("pending"),
            ],
            occurredAt: .now
        )
        try await Store.shared.insert(event)

        var set = outgoingPending[viewerId] ?? []
        set.insert(profileUserId)
        outgoingPending[viewerId] = set
    }

    /// Dev / future: mark mutual connection after accept (both sides).
    func markConnected(_ a: UUID, _ b: UUID) {
        guard a != b else { return }
        insertPair(&mutualConnected, a, b: b)
        outgoingPending[a]?.remove(b)
        outgoingPending[b]?.remove(a)
    }

    /// Viewer declines an inbound request from `otherUserId`.
    func declineIncoming(from otherUserId: UUID, viewerId: UUID) {
        outgoingPending[otherUserId]?.remove(viewerId)
    }

    func clearSession() {
        outgoingPending.removeAll()
        mutualConnected.removeAll()
    }

    private func insertPair(_ dict: inout [UUID: Set<UUID>], _ a: UUID, b: UUID) {
        var sa = dict[a] ?? []
        sa.insert(b)
        dict[a] = sa
        var sb = dict[b] ?? []
        sb.insert(a)
        dict[b] = sb
    }
}
