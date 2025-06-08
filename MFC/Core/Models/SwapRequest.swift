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

// MARK: - Database Response Models
struct SwapRequestResponse: Codable {
    let id: String
    let requester_id: String
    let current_holder_id: String
    let tool_ids: [String]
    let status: String
    let message: String?
    let created_at: String
    let responded_at: String?
    let response_message: String?
    
    func toSwapRequest() -> SwapRequest? {
        guard let id = UUID(uuidString: self.id),
              let requesterId = UUID(uuidString: requester_id),
              let currentHolderId = UUID(uuidString: current_holder_id),
              let status = SwapRequestStatus(rawValue: status),
              let createdAt = ISO8601DateFormatter().date(from: created_at) else {
            return nil
        }
        
        let toolIds = tool_ids.compactMap { UUID(uuidString: $0) }
        let respondedAt = responded_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return SwapRequest(
            id: id,
            requesterId: requesterId,
            currentHolderId: currentHolderId,
            toolIds: toolIds,
            status: status,
            message: message,
            createdAt: createdAt,
            respondedAt: respondedAt,
            responseMessage: response_message
        )
    }
}

// MARK: - Database Insert/Update Models
struct SwapRequestInsert: Codable {
    let id: String
    let requester_id: String
    let current_holder_id: String
    let tool_ids: [String]
    let status: String
    let message: String?
    let created_at: String
    
    init(from swapRequest: SwapRequest) {
        self.id = swapRequest.id.uuidString
        self.requester_id = swapRequest.requesterId.uuidString
        self.current_holder_id = swapRequest.currentHolderId.uuidString
        self.tool_ids = swapRequest.toolIds.map { $0.uuidString }
        self.status = swapRequest.status.rawValue
        self.message = swapRequest.message
        self.created_at = ISO8601DateFormatter().string(from: swapRequest.createdAt)
    }
}

struct SwapRequestUpdate: Codable {
    let status: String?
    let responded_at: String?
    let response_message: String?
    
    init(status: SwapRequestStatus? = nil, responseMessage: String? = nil) {
        self.status = status?.rawValue
        self.responded_at = status != nil ? ISO8601DateFormatter().string(from: Date()) : nil
        self.response_message = responseMessage
    }
} 