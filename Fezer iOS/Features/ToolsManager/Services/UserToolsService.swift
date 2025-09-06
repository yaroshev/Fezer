import Foundation

// MARK: - User Tools Service
class UserToolsService: ObservableObject {
    static let shared = UserToolsService()
    
    @Published var assignedTools: [Tool] = []
    @Published var isLoading = false
    @Published var error: String?
    
    private let toolService = ToolTrackingService.shared
    
    private init() {}
    
    // MARK: - Fetch User's Assigned Tools
    
    /// Fetch tools assigned to the current user
    func fetchAssignedTools(for userId: UUID) async throws -> [Tool] {
        print("UserToolsService: Fetching tools assigned to user: \(userId)")
        
        let query = SupabaseService.shared.supabaseClient.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .eq("assigned_to", value: userId.uuidString)
            .eq("status", value: "checked-out")
            .order("name", ascending: true)
        
        do {
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolWithProjectResponse].self, from: response.data)
            
            let tools = toolResponses.compactMap { $0.toTool() }
            print("UserToolsService: Successfully fetched \(tools.count) assigned tools")
            
            await MainActor.run {
                self.assignedTools = tools
            }
            
            return tools
        } catch {
            print("UserToolsService: Error fetching assigned tools: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Refresh assigned tools for current user
    func refreshAssignedTools() async {
        guard let currentUser = await getCurrentUser() else { return }
        
        await MainActor.run {
            isLoading = true
            error = nil
        }
        
        do {
            _ = try await fetchAssignedTools(for: currentUser.id)
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
        
        await MainActor.run {
            isLoading = false
        }
    }
    
    // MARK: - Tool Value Calculations
    
    /// Calculate total value of assigned tools
    var totalAssignedValue: Double {
        return assignedTools.compactMap { $0.purchasePrice }.reduce(0, +)
    }
    
    /// Formatted total value string
    var formattedTotalValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: totalAssignedValue)) ?? "$0.00"
    }
    
    /// Count of assigned tools
    var assignedToolCount: Int {
        return assignedTools.count
    }
    
    /// Check if user has any assigned tools
    var hasAssignedTools: Bool {
        return !assignedTools.isEmpty
    }
    
    // MARK: - Tool Return Operations
    
    /// Return multiple tools by scanning their QR codes
    func returnTools(_ tools: [Tool]) async throws {
        print("UserToolsService: Returning \(tools.count) tools")
        
        for tool in tools {
            var updatedTool = tool
            updatedTool.status = .available
            updatedTool.assignedTo = nil
            
            // Update tool in database
            _ = try await toolService.updateTool(updatedTool)
            
            // Log the return action
            if let currentUser = await getCurrentUser() {
                let returnLog = ToolLog(
                    toolId: tool.id,
                    userId: currentUser.id,
                    action: .checkIn,
                    notes: "Tool returned via scanner"
                )
                try await toolService.addToolLog(returnLog)
            }
        }
        
        // Refresh assigned tools after return
        await refreshAssignedTools()
        
        print("UserToolsService: Successfully returned \(tools.count) tools")
    }
    
    /// Return a single tool by QR code
    func returnTool(qrCode: String) async throws -> Tool? {
        print("UserToolsService: Returning tool with QR code: \(qrCode)")
        
        // Find the tool by QR code
        guard let tool = try await toolService.fetchTool(byQRCode: qrCode) else {
            throw ToolTrackingError.toolNotFound
        }
        
        // Verify the tool is assigned to current user
        guard let currentUser = await getCurrentUser(),
              tool.assignedTo == currentUser.id else {
            throw ToolTrackingError.unauthorizedAccess("This tool is not assigned to you")
        }
        
        // Return the tool
        try await returnTools([tool])
        
        return tool
    }
    
    // MARK: - Helper Methods
    
    private func getCurrentUser() async -> User? {
        return await MainActor.run {
            AuthManager.shared.currentUser
        }
    }
} 