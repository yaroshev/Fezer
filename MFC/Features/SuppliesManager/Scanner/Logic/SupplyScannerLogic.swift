import SwiftUI
import Foundation

@MainActor
class SupplyScannerLogic: ObservableObject {
    @Published var scannedSupplies: [Supply] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var userCache: [UUID: User] = [:] // Cache for user info (names, not just emails)
    
    private let toolService = SupplyTrackingService.shared
    private let swapService = SwapRequestService.shared
    let user: User // Make this public so ScannedSupplyRow can access it
    
    // Callback for successful operations (e.g., to collapse sheet)
    var onSuccessfulOperation: (() -> Void)?
    
    init(user: User) {
        self.user = user
    }
    
    // MARK: - Supply Scanning
    
    func scanSupply(qrCode: String) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                print("🔍 SupplyScannerLogic: Scanning QR code: \(qrCode)")
                if let tool = try await toolService.fetchSupply(byQRCode: qrCode) {
                    print("✅ SupplyScannerLogic: Found tool: \(tool.name), status: \(tool.status), assignedTo: \(tool.assignedTo?.uuidString ?? "nil")")
                    await handleScannedSupply(tool)
                } else {
                    print("❌ SupplyScannerLogic: Supply not found for QR code: \(qrCode)")
                    await setError("Supply not found in database")
                }
            } catch {
                print("❌ SupplyScannerLogic: Error scanning tool: \(error)")
                await setError("Failed to scan tool: \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    private func handleScannedSupply(_ tool: Supply) async {
        if scannedSupplies.contains(where: { $0.id == tool.id }) {
            await setError("Supply already scanned")
        } else {
            scannedSupplies.append(tool)
            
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
            
            if let userData = try? JSONDecoder().decode(SupplyUserResponse.self, from: response.data) {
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
    
    // MARK: - Supply Operations
    
    func takeAvailableSupplies() {
        let availableSupplies = scannedSupplies.filter { $0.status == .available }
        guard !availableSupplies.isEmpty else { return }
        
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
                performSupplyOperation(tools: availableSupplies, operation: .checkout)
            }
        }
    }
    
    func returnMySupplies() {
        let mySupplies = scannedSupplies.filter { $0.assignedTo == user.id }
        guard !mySupplies.isEmpty else { return }
        
        performSupplyOperation(tools: mySupplies, operation: .checkin)
    }
    
    func requestSupplySwap() {
        let checkedOutSupplies = scannedSupplies.filter { 
            $0.status == .checkedOut && $0.assignedTo != user.id 
        }
        guard !checkedOutSupplies.isEmpty else { return }
        
        // Group tools by current holder
        let toolsByHolder = Dictionary(grouping: checkedOutSupplies) { $0.assignedTo! }
        
        // Create swap requests for each holder
        performSwapRequest(toolsByHolder: toolsByHolder)
    }
    
    private func performSupplyOperation(tools: [Supply], operation: SupplyOperation) {
        guard !isLoading else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                print("🔄 SupplyScannerLogic: Starting \(operation.description) for \(tools.count) tools")
                
                var successMessage = ""
                
                switch operation {
                case .checkout:
                    let result = try await toolService.batchCheckOutSupplies(
                        tools,
                        to: user.id,
                        notes: "Checked out via mobile app",
                        location: "Job Site"
                    )
                    successMessage = result.message
                    print("✅ SupplyScannerLogic: Successfully checked out \(result.tools.count) tools")
                    
                case .checkin:
                    let result = try await toolService.batchCheckInSupplies(
                        tools,
                        by: user.id,
                        notes: "Returned via mobile app",
                        location: "Job Site"
                    )
                    successMessage = result.message
                    print("✅ SupplyScannerLogic: Successfully checked in \(result.tools.count) tools")
                }
                
                await clearScannedSupplies()
                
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
                print("❌ SupplyScannerLogic: Error in \(operation.description): \(error)")
                await setError("Failed to \(operation.description): \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    private func performSwapRequest(toolsByHolder: [UUID: [Supply]]) {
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
                    
                    print("✅ SupplyScannerLogic: Created swap request \(swapRequest.id) for \(tools.count) tools from \(holderName)")
                    successCount += tools.count
                }
                
                await clearScannedSupplies()
                await setError("Swap request sent for \(successCount) tool(s). You'll be notified when the holder responds.")
                
                // Trigger success callback
                onSuccessfulOperation?()
                
            } catch {
                print("❌ SupplyScannerLogic: Error creating swap request: \(error)")
                await setError("Failed to create swap request: \(error.localizedDescription)")
            }
            
            await setLoading(false)
        }
    }
    
    // MARK: - Supply Management
    
    func removeSupply(_ tool: Supply) {
        scannedSupplies.removeAll { $0.id == tool.id }
        
        // Clear error message when removing tools
        if scannedSupplies.isEmpty {
            errorMessage = nil
        }
    }
    
    func clearScannedSupplies() async {
        scannedSupplies.removeAll()
        errorMessage = nil
    }
    
    // MARK: - Supply Categories
    
    var availableSupplies: [Supply] {
        scannedSupplies.filter { $0.status == .available }
    }
    
    var myCheckedOutSupplies: [Supply] {
        scannedSupplies.filter { $0.status == .checkedOut && $0.assignedTo == user.id }
    }
    
    var othersCheckedOutSupplies: [Supply] {
        scannedSupplies.filter { $0.status == .checkedOut && $0.assignedTo != user.id }
    }
    
    var brokenSupplies: [Supply] {
        scannedSupplies.filter { $0.status == .maintenance }
    }
    
    // Legacy computed properties for backward compatibility
    var checkedOutSupplies: [Supply] {
        scannedSupplies.filter { $0.status == .checkedOut }
    }
    
    var hasAvailableSupplies: Bool {
        !availableSupplies.isEmpty
    }
    
    var hasMyCheckedOutSupplies: Bool {
        !myCheckedOutSupplies.isEmpty
    }
    
    var hasOthersCheckedOutSupplies: Bool {
        !othersCheckedOutSupplies.isEmpty
    }
    
    var hasCheckedOutSupplies: Bool {
        !checkedOutSupplies.isEmpty
    }
    
    var hasBrokenSupplies: Bool {
        !brokenSupplies.isEmpty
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
    
    func getSupplyStatusDisplay(for tool: Supply) -> String {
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
        if hasAvailableSupplies && hasMyCheckedOutSupplies {
            return "Take \(availableSupplies.count) Supplies"
        } else if hasAvailableSupplies {
            return "Take \(availableSupplies.count) Supplies"
        } else if hasMyCheckedOutSupplies {
            return "Return \(myCheckedOutSupplies.count) Supplies"
        } else if hasOthersCheckedOutSupplies {
            return "Request Swap for \(othersCheckedOutSupplies.count) Supplies"
        } else {
            return "No Actions Available"
        }
    }
    
    var primaryButtonAction: (() -> Void)? {
        if hasAvailableSupplies {
            return takeAvailableSupplies
        } else if hasMyCheckedOutSupplies {
            return returnMySupplies
        } else if hasOthersCheckedOutSupplies {
            return requestSupplySwap
        } else {
            return nil
        }
    }
    
    var shouldShowSecondaryButton: Bool {
        (hasAvailableSupplies && hasMyCheckedOutSupplies) || 
        (hasAvailableSupplies && hasOthersCheckedOutSupplies) ||
        (hasMyCheckedOutSupplies && hasOthersCheckedOutSupplies)
    }
    
    var secondaryButtonTitle: String {
        if hasAvailableSupplies && hasMyCheckedOutSupplies {
            return "Return \(myCheckedOutSupplies.count) Supplies"
        } else if hasAvailableSupplies && hasOthersCheckedOutSupplies {
            return "Request Swap for \(othersCheckedOutSupplies.count) Supplies"
        } else if hasMyCheckedOutSupplies && hasOthersCheckedOutSupplies {
            return "Request Swap for \(othersCheckedOutSupplies.count) Supplies"
        }
        return "Secondary Action"
    }
    
    var secondaryButtonAction: (() -> Void)? {
        if hasAvailableSupplies && hasMyCheckedOutSupplies {
            return returnMySupplies
        } else if hasOthersCheckedOutSupplies {
            return requestSupplySwap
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

enum SupplyOperation {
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
struct SupplyUserResponse: Codable {
    let id: String
    let email: String
    let first_name: String?
    let last_name: String?
    let role: String
} 