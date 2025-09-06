import SwiftUI
import Foundation

@MainActor
class ToolScannerLogic: ObservableObject {
    @Published var scannedTools: [Tool] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var userCache: [UUID: User] = [:] // Cache for user info (names, not just emails)
    
    private let toolService = ToolTrackingService.shared
    private let swapService = SwapRequestService.shared
    let user: User // Make this public so ScannedToolRow can access it
    
    // Callback for successful operations (e.g., to collapse sheet)
    var onSuccessfulOperation: (() -> Void)?
    
    init(user: User) {
        self.user = user
    }
    
    // MARK: - Tool Scanning
    
    func scanTool(qrCode: String) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                print("🔍 ToolScannerLogic: Scanning QR code: \(qrCode)")
                if let tool = try await toolService.fetchTool(byQRCode: qrCode) {
                    print("✅ ToolScannerLogic: Found tool: \(tool.name), status: \(tool.status), assignedTo: \(tool.assignedTo?.uuidString ?? "nil")")
                    await handleScannedTool(tool)
                } else {
                    print("❌ ToolScannerLogic: Tool not found for QR code: \(qrCode)")
                    await setError("Tool not found in database")
                }
            } catch {
                print("❌ ToolScannerLogic: Error scanning tool: \(error)")
                await setError("Failed to scan tool: \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    private func handleScannedTool(_ tool: Tool) async {
        if scannedTools.contains(where: { $0.id == tool.id }) {
            await setError("Tool already scanned")
        } else {
            scannedTools.append(tool)
            
            // Cache user info if tool is checked out to someone
            if let assignedUserId = tool.assignedTo, userCache[assignedUserId] == nil {
                await fetchAndCacheUserInfo(userId: assignedUserId)
            }
            
            // Clear any previous errors when successfully scanning
            errorMessage = nil
        }
    }
    
    private func fetchAndCacheUserInfo(userId: UUID) async {
        do {
            // Fetch user from database using Supabase
            let supabase = SupabaseService.shared.supabaseClient
            let query = supabase.from("users")
                .select("id, email, first_name, last_name, role")
                .eq("id", value: userId.uuidString)
                .single()
            
            let response = try await query.execute()
            
            if let userData = try? JSONDecoder().decode(UserResponse.self, from: response.data) {
                let user = User(
                    id: UUID(uuidString: userData.id) ?? userId,
                    email: userData.email,
                    firstName: userData.first_name,
                    lastName: userData.last_name,
                    role: User.UserRole(rawValue: userData.role) ?? .employee
                )
                userCache[userId] = user
            } else {
                // Create a fallback user with just the ID
                userCache[userId] = User(
                    id: userId,
                    email: "unknown@example.com",
                    firstName: nil,
                    lastName: nil,
                    role: .employee
                )
            }
        } catch {
            print("Failed to fetch user info: \(error)")
            // Create a fallback user
            userCache[userId] = User(
                id: userId,
                email: "unknown@example.com",
                firstName: nil,
                lastName: nil,
                role: .employee
            )
        }
    }
    
    // MARK: - Tool Operations
    
    func takeAvailableTools() {
        let availableTools = scannedTools.filter { $0.status == .available }
        guard !availableTools.isEmpty else { return }
        
        // Check if user is clocked in before allowing tool checkout
        Task {
            let isClockedIn = await MainActor.run {
                ClockInOutManager.shared.isClockedIn
            }
            
            if !isClockedIn {
                await setError("You must be clocked in to check out tools")
                return
            }
            
            await MainActor.run {
                performToolOperation(tools: availableTools, operation: .checkout)
            }
        }
    }
    
    func returnMyTools() {
        let myTools = scannedTools.filter { $0.assignedTo == user.id }
        guard !myTools.isEmpty else { return }
        
        performToolOperation(tools: myTools, operation: .checkin)
    }
    
    func requestToolSwap() {
        let checkedOutTools = scannedTools.filter { 
            $0.status == .checkedOut && $0.assignedTo != user.id 
        }
        guard !checkedOutTools.isEmpty else { return }
        
        // Group tools by current holder
        let toolsByHolder = Dictionary(grouping: checkedOutTools) { $0.assignedTo! }
        
        // Create swap requests for each holder
        performSwapRequest(toolsByHolder: toolsByHolder)
    }
    
    private func performToolOperation(tools: [Tool], operation: ToolOperation) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                print("🔄 ToolScannerLogic: Starting \(operation.description) for \(tools.count) tools")
                
                var successMessage = ""
                
                switch operation {
                case .checkout:
                    let result = try await toolService.batchCheckOutTools(
                        tools,
                        to: user.id,
                        notes: "Checked out via mobile app",
                        location: "Job Site"
                    )
                    successMessage = result.message
                    print("✅ ToolScannerLogic: Successfully checked out \(result.tools.count) tools")
                    
                case .checkin:
                    let result = try await toolService.batchCheckInTools(
                        tools,
                        by: user.id,
                        notes: "Returned via mobile app",
                        location: "Job Site"
                    )
                    successMessage = result.message
                    print("✅ ToolScannerLogic: Successfully checked in \(result.tools.count) tools")
                }
                
                await clearScannedTools()
                
                // Show success message briefly
                await setError(successMessage)
                
                // Clear success message after 3 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    Task {
                        await self.setError(nil)
                    }
                }
                
                // Trigger success callback (e.g., collapse sheet)
                onSuccessfulOperation?()
                
            } catch {
                print("❌ ToolScannerLogic: Error in \(operation.description): \(error)")
                await setError("Failed to \(operation.description): \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    private func performSwapRequest(toolsByHolder: [UUID: [Tool]]) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                var successCount = 0
                
                for (holderId, tools) in toolsByHolder {
                    let toolIds = tools.map { $0.id }
                    let holderName = getUserDisplay(for: holderId)
                    
                    let swapRequest = try await swapService.createSwapRequest(
                        requesterId: user.id,
                        currentHolderId: holderId,
                        toolIds: toolIds,
                        message: "Requesting to swap \(tools.count) tool(s) via mobile app"
                    )
                    
                    print("✅ ToolScannerLogic: Created swap request \(swapRequest.id) for \(tools.count) tools from \(holderName)")
                    successCount += tools.count
                }
                
                await clearScannedTools()
                await setError("Swap request sent for \(successCount) tool(s). You'll be notified when the holder responds.")
                
                // Trigger success callback
                onSuccessfulOperation?()
                
            } catch {
                print("❌ ToolScannerLogic: Error creating swap request: \(error)")
                await setError("Failed to create swap request: \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    // MARK: - Tool Management
    
    func removeTool(_ tool: Tool) {
        scannedTools.removeAll { $0.id == tool.id }
        
        // Clear error message when removing tools
        if scannedTools.isEmpty {
            errorMessage = nil
        }
    }
    
    func clearScannedTools() async {
        scannedTools.removeAll()
        errorMessage = nil
    }
    
    // MARK: - Tool Categories
    
    var availableTools: [Tool] {
        scannedTools.filter { $0.status == .available }
    }
    
    var myCheckedOutTools: [Tool] {
        scannedTools.filter { $0.status == .checkedOut && $0.assignedTo == user.id }
    }
    
    var othersCheckedOutTools: [Tool] {
        scannedTools.filter { $0.status == .checkedOut && $0.assignedTo != user.id }
    }
    
    var brokenTools: [Tool] {
        scannedTools.filter { $0.status == .maintenance }
    }
    
    // Legacy computed properties for backward compatibility
    var checkedOutTools: [Tool] {
        scannedTools.filter { $0.status == .checkedOut }
    }
    
    var hasAvailableTools: Bool {
        !availableTools.isEmpty
    }
    
    var hasMyCheckedOutTools: Bool {
        !myCheckedOutTools.isEmpty
    }
    
    var hasOthersCheckedOutTools: Bool {
        !othersCheckedOutTools.isEmpty
    }
    
    var hasCheckedOutTools: Bool {
        !checkedOutTools.isEmpty
    }
    
    var hasBrokenTools: Bool {
        !brokenTools.isEmpty
    }
    
    // MARK: - User Display Helpers
    
    func getUserDisplay(for userId: UUID) -> String {
        if userId == user.id {
            return "You"
        }
        
        if let cachedUser = userCache[userId] {
            return cachedUser.displayName
        }
        
        return "Unknown User"
    }
    
    func getToolStatusDisplay(for tool: Tool) -> String {
        switch tool.status {
        case .available:
            return "Available"
        case .checkedOut:
            if let assignedTo = tool.assignedTo {
                if assignedTo == user.id {
                    return "Checked out by you"
                } else {
                    return "Used by \(getUserDisplay(for: assignedTo))"
                }
            }
            return "Checked out"
        case .maintenance:
            return "Broken"
        case .lost:
            return "Lost"
        }
    }
    
    // MARK: - Button States
    
    var primaryButtonTitle: String {
        if hasAvailableTools && hasMyCheckedOutTools {
            return "Take \(availableTools.count) Tools"
        } else if hasAvailableTools {
            return "Take \(availableTools.count) Tools"
        } else if hasMyCheckedOutTools {
            return "Return \(myCheckedOutTools.count) Tools"
        } else if hasOthersCheckedOutTools {
            return "Request Swap for \(othersCheckedOutTools.count) Tools"
        } else {
            return "No Actions Available"
        }
    }
    
    var primaryButtonAction: (() -> Void)? {
        if hasAvailableTools {
            return takeAvailableTools
        } else if hasMyCheckedOutTools {
            return returnMyTools
        } else if hasOthersCheckedOutTools {
            return requestToolSwap
        } else {
            return nil
        }
    }
    
    var shouldShowSecondaryButton: Bool {
        (hasAvailableTools && hasMyCheckedOutTools) || 
        (hasAvailableTools && hasOthersCheckedOutTools) ||
        (hasMyCheckedOutTools && hasOthersCheckedOutTools)
    }
    
    var secondaryButtonTitle: String {
        if hasAvailableTools && hasMyCheckedOutTools {
            return "Return \(myCheckedOutTools.count) Tools"
        } else if hasAvailableTools && hasOthersCheckedOutTools {
            return "Request Swap for \(othersCheckedOutTools.count) Tools"
        } else if hasMyCheckedOutTools && hasOthersCheckedOutTools {
            return "Request Swap for \(othersCheckedOutTools.count) Tools"
        }
        return "Secondary Action"
    }
    
    var secondaryButtonAction: (() -> Void)? {
        if hasAvailableTools && hasMyCheckedOutTools {
            return returnMyTools
        } else if hasOthersCheckedOutTools {
            return requestToolSwap
        }
        return nil
    }
    
    // MARK: - Helper Methods
    
    private func setLoading(_ loading: Bool) async {
        isLoading = loading
    }
    
    private func setError(_ message: String?) async {
        errorMessage = message
    }
}

// MARK: - Supporting Types

enum ToolOperation {
    case checkout
    case checkin
    
    var description: String {
        switch self {
        case .checkout:
            return "check out tools"
        case .checkin:
            return "return tools"
        }
    }
}

// MARK: - Database Response Model for User
struct UserResponse: Codable {
    let id: String
    let email: String
    let first_name: String?
    let last_name: String?
    let role: String
} 