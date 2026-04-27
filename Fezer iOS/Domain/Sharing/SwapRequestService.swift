import Foundation

// MARK: - Swap Request Service (V2: uses api.event type='swap_request')

final class SwapRequestService {
    static let shared = SwapRequestService()

    private init() {}

    // MARK: - Create Swap Request

    func createSwapRequest(
        requesterId: UUID,
        currentHolderId: UUID,
        toolIds: [UUID],
        message: String? = nil
    ) async throws -> SwapRequest {
        let swapRequest = SwapRequest(
            requesterId: requesterId,
            currentHolderId: currentHolderId,
            toolIds: toolIds,
            message: message
        )

        let orgId = try await resolveOrgIdForUser(requesterId)
        let event = EventRecord(
            id: swapRequest.id,
            objectId: requesterId,
            orgId: orgId,
            type: .swapRequest,
            actorId: requesterId,
            payload: .compact([
                "current_holder_id": .string(currentHolderId.uuidString),
                "tool_ids": .array(toolIds.map { .string($0.uuidString) }),
                "status": .string(SwapRequestStatus.pending.rawValue),
                "message": .from(message)
            ]),
            occurredAt: swapRequest.createdAt
        )
        try await Store.shared.insert(event)
        return swapRequest
    }

    // MARK: - Respond to Swap Request

    func approveSwapRequest(
        _ swapRequest: SwapRequest,
        responseMessage: String? = nil
    ) async throws -> SwapRequest {
        var updated = swapRequest
        updated.status = .approved
        updated.respondedAt = Date()
        updated.responseMessage = responseMessage

        try await updateSwapEvent(updated)
        try await transferToolsForSwapRequest(updated)
        return updated
    }

    func denySwapRequest(
        _ swapRequest: SwapRequest,
        responseMessage: String? = nil
    ) async throws -> SwapRequest {
        var updated = swapRequest
        updated.status = .denied
        updated.respondedAt = Date()
        updated.responseMessage = responseMessage

        try await updateSwapEvent(updated)
        return updated
    }

    func cancelSwapRequest(_ swapRequest: SwapRequest) async throws -> SwapRequest {
        var updated = swapRequest
        updated.status = .cancelled
        updated.respondedAt = Date()
        updated.responseMessage = "Cancelled by requester"

        try await updateSwapEvent(updated)
        return updated
    }

    // MARK: - Fetch Swap Requests

    func fetchPendingSwapRequests(for userId: UUID) async throws -> [SwapRequest] {
        let events = try await Store.shared.events(type: .swapRequest, limit: 200)
        return events.compactMap { $0.toSwapRequest() }
            .filter { $0.currentHolderId == userId && $0.status == .pending }
    }

    func fetchMySwapRequests(for userId: UUID) async throws -> [SwapRequest] {
        let events = try await Store.shared.events(type: .swapRequest, actorId: userId, limit: 200)
        return events.compactMap { $0.toSwapRequest() }
    }

    // MARK: - Private Helpers

    private func updateSwapEvent(_ swapRequest: SwapRequest) async throws {
        let payload: [String: JSONValue] = .compact([
            "current_holder_id": .string(swapRequest.currentHolderId.uuidString),
            "tool_ids": .array(swapRequest.toolIds.map { .string($0.uuidString) }),
            "status": .string(swapRequest.status.rawValue),
            "message": .from(swapRequest.message),
            "responded_at": .from(swapRequest.respondedAt.map(Formatters.iso8601.string(from:))),
            "response_message": .from(swapRequest.responseMessage)
        ])
        try await Store.shared.updateEventPayload(eventId: swapRequest.id, payload: payload)
    }

    private func transferToolsForSwapRequest(_ swapRequest: SwapRequest) async throws {
        let toolService = ToolService.shared
        for toolId in swapRequest.toolIds {
            if let tool = try await toolService.fetch(byId: toolId) {
                _ = try await toolService.transfer(
                    tool,
                    from: swapRequest.currentHolderId,
                    to: swapRequest.requesterId,
                    notes: "Tool transferred via swap request"
                )
            }
        }
    }

    private func resolveOrgIdForUser(_ userId: UUID) async throws -> UUID {
        if let membership = try await Store.shared.memberships(userId: userId).first {
            return membership.orgId
        }
        throw SwapRequestError.invalidData
    }

}

private extension EventRecord {
    func toSwapRequest() -> SwapRequest? {
        guard type == EventRecord.swapRequest,
              let requesterId = actorId,
              let holderId = payload.uuid("current_holder_id"),
              let statusRaw = payload.string("status"),
              let status = SwapRequestStatus(rawValue: statusRaw) else {
            return nil
        }

        return SwapRequest(
            id: id,
            requesterId: requesterId,
            currentHolderId: holderId,
            toolIds: payload.strings("tool_ids").compactMap(UUID.init(uuidString:)),
            status: status,
            message: payload.string("message"),
            createdAt: occurredAt,
            respondedAt: payload.date("responded_at"),
            responseMessage: payload.string("response_message")
        )
    }
}

// MARK: - Errors

enum SwapRequestError: LocalizedError {
    case invalidData

    var errorDescription: String? { "Invalid swap request data" }
}
