import Foundation

// MARK: - SwapRequest Model
struct SwapRequest: Identifiable, Codable {
    let id: UUID
    let requesterId: UUID
    let currentHolderId: UUID
    let toolIds: [UUID]
    var status: SwapRequestStatus
    let message: String?
    let createdAt: Date
    var respondedAt: Date?
    var responseMessage: String?
    
    init(
        id: UUID = UUID(),
        requesterId: UUID,
        currentHolderId: UUID,
        toolIds: [UUID],
        status: SwapRequestStatus = .pending,
        message: String? = nil,
        createdAt: Date = Date(),
        respondedAt: Date? = nil,
        responseMessage: String? = nil
    ) {
        self.id = id
        self.requesterId = requesterId
        self.currentHolderId = currentHolderId
        self.toolIds = toolIds
        self.status = status
        self.message = message
        self.createdAt = createdAt
        self.respondedAt = respondedAt
        self.responseMessage = responseMessage
    }
}

// MARK: - SwapRequestStatus Enum
enum SwapRequestStatus: String, Codable, CaseIterable {
    case pending = "pending"
    case approved = "approved"
    case denied = "denied"
    case cancelled = "cancelled"
    
    var displayName: String {
        switch self {
        case .pending:
            return "Pending"
        case .approved:
            return "Approved"
        case .denied:
            return "Denied"
        case .cancelled:
            return "Cancelled"
        }
    }
    
    var color: String {
        switch self {
        case .pending:
            return "orange"
        case .approved:
            return "green"
        case .denied:
            return "red"
        case .cancelled:
            return "gray"
        }
    }
}

// V2: SwapRequests are stored as api.event (type='swap_request').
// DTOs are handled internally by SwapRequestService. 