import Foundation
import Supabase

// MARK: - Swap Request Service
class SwapRequestService: ObservableObject {
    static let shared = SwapRequestService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Create Swap Request
    
    /// Create a new swap request for tools
    func createSwapRequest(
        requesterId: UUID,
        currentHolderId: UUID,
        toolIds: [UUID],
        message: String? = nil
    ) async throws -> SwapRequest {
        print("SwapRequestService: Creating swap request from \(requesterId) to \(currentHolderId) for \(toolIds.count) tools")
        
        let swapRequest = SwapRequest(
            requesterId: requesterId,
            currentHolderId: currentHolderId,
            toolIds: toolIds,
            message: message
        )
        
        let swapRequestInsert = SwapRequestInsert(from: swapRequest)
        
        let query = try supabase.from("swap_requests")
            .insert(swapRequestInsert)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let swapRequestResponse = try JSONDecoder().decode(SwapRequestResponse.self, from: response.data)
            
            guard let newSwapRequest = swapRequestResponse.toSwapRequest() else {
                throw SwapRequestError.invalidData
            }
            
            // Send notification to current holder
            try await sendSwapRequestNotification(swapRequest: newSwapRequest)
            
            print("SwapRequestService: Successfully created swap request: \(newSwapRequest.id)")
            return newSwapRequest
        } catch {
            print("SwapRequestService: Error creating swap request: \(error)")
            throw SwapRequestError.createFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Respond to Swap Request
    
    /// Approve a swap request and transfer tools
    func approveSwapRequest(
        _ swapRequest: SwapRequest,
        responseMessage: String? = nil
    ) async throws -> SwapRequest {
        print("SwapRequestService: Approving swap request: \(swapRequest.id)")
        
        do {
            // Update swap request status
            let updatedRequest = try await updateSwapRequestStatus(
                swapRequest,
                status: .approved,
                responseMessage: responseMessage
            )
            
            // Transfer tools to requester
            try await transferToolsForSwapRequest(updatedRequest)
            
            // Send notification to requester
            try await sendSwapResponseNotification(swapRequest: updatedRequest, approved: true)
            
            print("SwapRequestService: Successfully approved swap request")
            return updatedRequest
        } catch {
            print("SwapRequestService: Error approving swap request: \(error)")
            throw error
        }
    }
    
    /// Deny a swap request
    func denySwapRequest(
        _ swapRequest: SwapRequest,
        responseMessage: String? = nil
    ) async throws -> SwapRequest {
        print("SwapRequestService: Denying swap request: \(swapRequest.id)")
        
        do {
            let updatedRequest = try await updateSwapRequestStatus(
                swapRequest,
                status: .denied,
                responseMessage: responseMessage
            )
            
            // Send notification to requester
            try await sendSwapResponseNotification(swapRequest: updatedRequest, approved: false)
            
            print("SwapRequestService: Successfully denied swap request")
            return updatedRequest
        } catch {
            print("SwapRequestService: Error denying swap request: \(error)")
            throw error
        }
    }
    
    /// Cancel a swap request (by requester)
    func cancelSwapRequest(_ swapRequest: SwapRequest) async throws -> SwapRequest {
        print("SwapRequestService: Cancelling swap request: \(swapRequest.id)")
        
        return try await updateSwapRequestStatus(
            swapRequest,
            status: .cancelled,
            responseMessage: "Cancelled by requester"
        )
    }
    
    // MARK: - Fetch Swap Requests
    
    /// Fetch pending swap requests for a user (as current holder)
    func fetchPendingSwapRequests(for userId: UUID) async throws -> [SwapRequest] {
        print("SwapRequestService: Fetching pending swap requests for user: \(userId)")
        
        let query = supabase.from("swap_requests")
            .select()
            .eq("current_holder_id", value: userId.uuidString)
            .eq("status", value: "pending")
            .order("created_at", ascending: false)
        
        do {
            let response = try await query.execute()
            let swapRequestResponses = try JSONDecoder().decode([SwapRequestResponse].self, from: response.data)
            
            let swapRequests = swapRequestResponses.compactMap { $0.toSwapRequest() }
            print("SwapRequestService: Successfully fetched \(swapRequests.count) pending swap requests")
            return swapRequests
        } catch {
            print("SwapRequestService: Error fetching pending swap requests: \(error)")
            throw SwapRequestError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch swap requests made by a user (as requester)
    func fetchMySwapRequests(for userId: UUID) async throws -> [SwapRequest] {
        print("SwapRequestService: Fetching swap requests made by user: \(userId)")
        
        let query = supabase.from("swap_requests")
            .select()
            .eq("requester_id", value: userId.uuidString)
            .order("created_at", ascending: false)
        
        do {
            let response = try await query.execute()
            let swapRequestResponses = try JSONDecoder().decode([SwapRequestResponse].self, from: response.data)
            
            let swapRequests = swapRequestResponses.compactMap { $0.toSwapRequest() }
            print("SwapRequestService: Successfully fetched \(swapRequests.count) swap requests made by user")
            return swapRequests
        } catch {
            print("SwapRequestService: Error fetching user's swap requests: \(error)")
            throw SwapRequestError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Private Helper Methods
    
    private func updateSwapRequestStatus(
        _ swapRequest: SwapRequest,
        status: SwapRequestStatus,
        responseMessage: String? = nil
    ) async throws -> SwapRequest {
        let swapRequestUpdate = SwapRequestUpdate(
            status: status,
            responseMessage: responseMessage
        )
        
        let query = try supabase.from("swap_requests")
            .update(swapRequestUpdate)
            .eq("id", value: swapRequest.id.uuidString)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let swapRequestResponse = try JSONDecoder().decode(SwapRequestResponse.self, from: response.data)
            
            guard let updatedSwapRequest = swapRequestResponse.toSwapRequest() else {
                throw SwapRequestError.invalidData
            }
            
            return updatedSwapRequest
        } catch {
            throw SwapRequestError.updateFailed(error.localizedDescription)
        }
    }
    
    private func transferToolsForSwapRequest(_ swapRequest: SwapRequest) async throws {
        let toolService = ToolTrackingService.shared
        
        // Fetch the tools to transfer
        var toolsToTransfer: [Tool] = []
        for toolId in swapRequest.toolIds {
            if let tool = try await toolService.fetchTool(byId: toolId) {
                toolsToTransfer.append(tool)
            }
        }
        
        // Transfer each tool
        for tool in toolsToTransfer {
            _ = try await toolService.transferTool(
                tool,
                from: swapRequest.currentHolderId,
                to: swapRequest.requesterId,
                notes: "Tool transferred via swap request",
                location: "Job Site"
            )
        }
    }
    
    private func sendSwapRequestNotification(swapRequest: SwapRequest) async throws {
        print("📱 Sending swap request notification to user: \(swapRequest.currentHolderId)")
        
        let notification = Notification(
            userId: swapRequest.currentHolderId,
            title: "Tool Swap Request",
            message: "Someone has requested to swap tools with you",
            type: .swapRequest,
            relatedId: swapRequest.id.uuidString
        )
        
        _ = try await NotificationService.shared.createNotification(notification)
    }
    
    private func sendSwapResponseNotification(swapRequest: SwapRequest, approved: Bool) async throws {
        let title = approved ? "Swap Request Approved" : "Swap Request Denied"
        let message = approved ? "Your tool swap request has been approved" : "Your tool swap request has been denied"
        
        print("📱 Sending swap response notification to user: \(swapRequest.requesterId)")
        
        let notification = Notification(
            userId: swapRequest.requesterId,
            title: title,
            message: message,
            type: .swapResponse,
            relatedId: swapRequest.id.uuidString
        )
        
        _ = try await NotificationService.shared.createNotification(notification)
    }
}

// MARK: - Swap Request Errors
enum SwapRequestError: LocalizedError {
    case createFailed(String)
    case updateFailed(String)
    case fetchFailed(String)
    case transferFailed(String)
    case invalidData
    case notificationFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .createFailed(let message):
            return "Failed to create swap request: \(message)"
        case .updateFailed(let message):
            return "Failed to update swap request: \(message)"
        case .fetchFailed(let message):
            return "Failed to fetch swap requests: \(message)"
        case .transferFailed(let message):
            return "Failed to transfer tools: \(message)"
        case .invalidData:
            return "Invalid swap request data"
        case .notificationFailed(let message):
            return "Failed to send notification: \(message)"
        }
    }
} 