import Foundation
import Supabase

// MARK: - Tool Tracking Service
class ToolTrackingService: ObservableObject {
    static let shared = ToolTrackingService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Tool Operations
    
    /// Fetch all tools from database with project information
    func fetchTools() async throws -> [Tool] {
        print("ToolTrackingService: Fetching all tools with project info")
        
        let query = supabase.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .order("created_at", ascending: false)
        
        do {
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolWithProjectResponse].self, from: response.data)
            
            let tools = toolResponses.compactMap { $0.toTool() }
            print("ToolTrackingService: Successfully fetched \(tools.count) tools")
            return tools
        } catch {
            print("ToolTrackingService: Error fetching tools: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch tools by project
    func fetchTools(for projectId: UUID) async throws -> [Tool] {
        print("ToolTrackingService: Fetching tools for project: \(projectId)")
        
        let query = supabase.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .eq("project_id", value: projectId.uuidString)
            .order("name", ascending: true)
        
        do {
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolWithProjectResponse].self, from: response.data)
            
            let tools = toolResponses.compactMap { $0.toTool() }
            print("ToolTrackingService: Successfully fetched \(tools.count) tools for project")
            return tools
        } catch {
            print("ToolTrackingService: Error fetching tools for project: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch available tools only
    func fetchAvailableTools() async throws -> [Tool] {
        print("ToolTrackingService: Fetching available tools")
        
        let query = supabase.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .eq("status", value: "available")
            .order("name", ascending: true)
        
        do {
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolWithProjectResponse].self, from: response.data)
            
            let tools = toolResponses.compactMap { $0.toTool() }
            print("ToolTrackingService: Successfully fetched \(tools.count) available tools")
            return tools
        } catch {
            print("ToolTrackingService: Error fetching available tools: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch tool by ID
    func fetchTool(byId toolId: UUID) async throws -> Tool? {
        print("ToolTrackingService: Fetching tool with ID: \(toolId)")
        
        let query = supabase.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .eq("id", value: toolId.uuidString)
            .single()
        
        do {
            let response = try await query.execute()
            let toolResponse = try JSONDecoder().decode(ToolWithProjectResponse.self, from: response.data)
            
            let tool = toolResponse.toTool()
            print("ToolTrackingService: Successfully fetched tool: \(tool?.name ?? "Unknown")")
            return tool
        } catch {
            print("ToolTrackingService: Error fetching tool by ID: \(error)")
            return nil // Return nil if tool not found instead of throwing
        }
    }
    
    /// Fetch tool by QR code
    func fetchTool(byQRCode qrCode: String) async throws -> Tool? {
        print("ToolTrackingService: Fetching tool with QR code: \(qrCode)")
        
        let query = supabase.from("tools")
            .select("""
                id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
                projects:project_id (
                    name,
                    location
                )
            """)
            .eq("qr_code", value: qrCode)
            .single()
        
        do {
            let response = try await query.execute()
            let toolResponse = try JSONDecoder().decode(ToolWithProjectResponse.self, from: response.data)
            
            let tool = toolResponse.toTool()
            print("ToolTrackingService: Successfully fetched tool: \(tool?.name ?? "Unknown")")
            return tool
        } catch {
            print("ToolTrackingService: Error fetching tool by QR code: \(error)")
            return nil // Return nil if tool not found instead of throwing
        }
    }
    
    /// Add new tool to inventory
    func addTool(_ tool: Tool) async throws -> Tool {
        print("ToolTrackingService: Adding new tool: \(tool.name)")
        
        let toolInsert = ToolInsert(from: tool)
        
        let query = try supabase.from("tools")
            .insert(toolInsert)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let toolResponse = try JSONDecoder().decode(ToolResponse.self, from: response.data)
            
            guard let newTool = toolResponse.toTool() else {
                throw ToolTrackingError.invalidData
            }
            
            // Log the creation
            let createLog = ToolLog(
                toolId: newTool.id,
                userId: await getCurrentUserId(), // Get current user ID asynchronously
                action: .created,
                notes: "Tool added to inventory"
            )
            try await addToolLog(createLog)
            
            print("ToolTrackingService: Successfully added tool: \(newTool.name)")
            return newTool
        } catch {
            print("ToolTrackingService: Error adding tool: \(error)")
            throw ToolTrackingError.addFailed(error.localizedDescription)
        }
    }
    
    /// Add multiple tools to inventory (batch operation)
    func addTools(_ tools: [Tool]) async throws -> [Tool] {
        print("ToolTrackingService: Adding \(tools.count) tools to inventory")
        
        guard !tools.isEmpty else { return [] }
        
        // Prepare tool inserts
        let toolInserts = tools.map { ToolInsert(from: $0) }
        
        do {
            // Batch insert tools
            let query = try supabase.from("tools")
                .insert(toolInserts)
                .select()
            
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolResponse].self, from: response.data)
            
            let newTools = toolResponses.compactMap { $0.toTool() }
            
            guard newTools.count == tools.count else {
                throw ToolTrackingError.invalidData
            }
            
            // Log the creation for each tool
            let currentUserId = await getCurrentUserId()
            let toolLogs = newTools.map { tool in
                ToolLog(
                    toolId: tool.id,
                    userId: currentUserId,
                    action: .created,
                    notes: "Tool added to inventory (batch)"
                )
            }
            
            // Batch insert logs
            try await batchAddToolLogs(toolLogs)
            
            print("ToolTrackingService: Successfully added \(newTools.count) tools")
            return newTools
        } catch {
            print("ToolTrackingService: Error adding tools: \(error)")
            throw ToolTrackingError.addFailed(error.localizedDescription)
        }
    }
    
    /// Update existing tool
    func updateTool(_ tool: Tool) async throws -> Tool {
        print("ToolTrackingService: Updating tool: \(tool.name)")
        
        let toolUpdate = ToolUpdate(
            name: tool.name,
            qrCode: tool.qrCode,
            status: tool.status,
            assignedTo: tool.assignedTo,
            category: tool.category,
            purchasePrice: tool.purchasePrice,
            serialNumber: tool.serialNumber,
            projectId: tool.projectId
        )
        
        let query = try supabase.from("tools")
            .update(toolUpdate)
            .eq("id", value: tool.id.uuidString)
            .select()
            .single()
        
        do {
            let response = try await query.execute()
            let toolResponse = try JSONDecoder().decode(ToolResponse.self, from: response.data)
            
            guard let updatedTool = toolResponse.toTool() else {
                throw ToolTrackingError.invalidData
            }
            
            print("ToolTrackingService: Successfully updated tool: \(updatedTool.name)")
            return updatedTool
        } catch {
            print("ToolTrackingService: Error updating tool: \(error)")
            throw ToolTrackingError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Delete tool from inventory
    func deleteTool(_ tool: Tool) async throws {
        print("ToolTrackingService: Deleting tool: \(tool.name)")
        
        let query = supabase.from("tools")
            .delete()
            .eq("id", value: tool.id.uuidString)
        
        do {
            _ = try await query.execute()
            print("ToolTrackingService: Successfully deleted tool: \(tool.name)")
        } catch {
            print("ToolTrackingService: Error deleting tool: \(error)")
            throw ToolTrackingError.deleteFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Tool Checkout/Checkin Operations
    
    /// Check out a tool to a user
    func checkOutTool(_ tool: Tool, to userId: UUID, notes: String? = nil, location: String? = nil) async throws -> Tool {
        print("ToolTrackingService: Checking out tool: \(tool.name) to user: \(userId)")
        
        // Check if user is clocked in before allowing checkout
        let isClockedIn = await checkIfUserIsClockedIn(userId: userId)
        guard isClockedIn else {
            throw ToolTrackingError.unauthorizedAccess("You must be clocked in to check out tools")
        }
        
        // Get current project from ClockInOutManager
        let currentProject = await MainActor.run {
            ClockInOutManager.shared.currentProject
        }
        
        // Update tool status and assignment
        var updatedTool = tool
        updatedTool.status = .checkedOut
        updatedTool.assignedTo = userId
        
        let updatedToolResult = try await updateTool(updatedTool)
        
        // Log the checkout
        let checkoutLog = ToolLog(
            toolId: tool.id,
            userId: userId,
            action: .checkOut,
            notes: notes,
            location: location,
            projectId: currentProject?.id,
            projectName: currentProject?.name
        )
        try await addToolLog(checkoutLog)
        
        print("ToolTrackingService: Successfully checked out tool: \(tool.name)")
        return updatedToolResult
    }
    
    /// Check in a tool from a user
    func checkInTool(_ tool: Tool, by userId: UUID, notes: String? = nil, location: String? = nil) async throws -> Tool {
        print("ToolTrackingService: Checking in tool: \(tool.name) by user: \(userId)")
        
        // Get current project from ClockInOutManager
        let currentProject = await MainActor.run {
            ClockInOutManager.shared.currentProject
        }
        
        // Update tool status and remove assignment
        var updatedTool = tool
        updatedTool.status = .available
        updatedTool.assignedTo = nil
        
        let updatedToolResult = try await updateTool(updatedTool)
        
        // Log the checkin
        let checkinLog = ToolLog(
            toolId: tool.id,
            userId: userId,
            action: .checkIn,
            notes: notes,
            location: location,
            projectId: currentProject?.id,
            projectName: currentProject?.name
        )
        try await addToolLog(checkinLog)
        
        print("ToolTrackingService: Successfully checked in tool: \(tool.name)")
        return updatedToolResult
    }
    
    /// Transfer tool between users
    func transferTool(_ tool: Tool, from fromUserId: UUID, to toUserId: UUID, notes: String? = nil, location: String? = nil) async throws -> Tool {
        print("ToolTrackingService: Transferring tool: \(tool.name) from \(fromUserId) to \(toUserId)")
        
        // Update tool assignment
        var updatedTool = tool
        updatedTool.assignedTo = toUserId
        
        let updatedToolResult = try await updateTool(updatedTool)
        
        // Log the transfer
        let transferLog = ToolLog(
            toolId: tool.id,
            userId: toUserId,
            action: .transfer,
            notes: notes ?? "Transferred from another user",
            location: location
        )
        try await addToolLog(transferLog)
        
        print("ToolTrackingService: Successfully transferred tool: \(tool.name)")
        return updatedToolResult
    }
    
    // MARK: - Tool Log Operations
    
    /// Fetch tool logs for a specific user
    func fetchToolLogs(for userId: UUID) async throws -> [ToolLog] {
        print("ToolTrackingService: Fetching tool logs for user: \(userId)")
        
        let query = supabase.from("tool_logs")
            .select("""
                id, tool_id, user_id, action, notes, location, timestamp, project_id,
                projects:project_id (
                    name
                )
            """)
            .eq("user_id", value: userId.uuidString)
            .order("timestamp", ascending: false)
            .limit(100) // Limit to last 100 entries
        
        do {
            let response = try await query.execute()
            let logResponses = try JSONDecoder().decode([ToolLogWithProjectResponse].self, from: response.data)
            
            let logs = logResponses.compactMap { $0.toToolLog() }
            print("ToolTrackingService: Successfully fetched \(logs.count) tool logs")
            return logs
        } catch {
            print("ToolTrackingService: Error fetching tool logs: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Add a tool log entry
    func addToolLog(_ toolLog: ToolLog) async throws {
        print("ToolTrackingService: Adding tool log for tool: \(toolLog.toolId)")
        
        let logInsert = ToolLogInsert(from: toolLog)
        
        do {
            _ = try await supabase.from("tool_logs")
                .insert(logInsert)
                .execute()
            
            print("ToolTrackingService: Successfully added tool log")
        } catch {
            print("ToolTrackingService: Error adding tool log: \(error)")
            throw ToolTrackingError.updateFailed("Failed to log tool action: \(error.localizedDescription)")
        }
    }
    
    /// Add multiple tool log entries (batch operation)
    func batchAddToolLogs(_ toolLogs: [ToolLog]) async throws {
        print("ToolTrackingService: Adding \(toolLogs.count) tool logs")
        
        guard !toolLogs.isEmpty else { return }
        
        let logInserts = toolLogs.map { ToolLogInsert(from: $0) }
        
        do {
            _ = try await supabase.from("tool_logs")
                .insert(logInserts)
                .execute()
            
            print("ToolTrackingService: Successfully added \(toolLogs.count) tool logs")
        } catch {
            print("ToolTrackingService: Error adding tool logs: \(error)")
            throw ToolTrackingError.updateFailed("Failed to log tool actions: \(error.localizedDescription)")
        }
    }
    
    /// Fetch tools checked out by a specific user
    func fetchToolsCheckedOut(by userId: UUID) async throws -> [Tool] {
        print("ToolTrackingService: Fetching tools checked out by user: \(userId)")
        
        let query = supabase.from("tools")
            .select()
            .eq("assigned_to", value: userId.uuidString)
            .eq("status", value: "checked-out")
            .order("name", ascending: true)
        
        do {
            let response = try await query.execute()
            let toolResponses = try JSONDecoder().decode([ToolResponse].self, from: response.data)
            
            let tools = toolResponses.compactMap { $0.toTool() }
            print("ToolTrackingService: Successfully fetched \(tools.count) checked out tools")
            return tools
        } catch {
            print("ToolTrackingService: Error fetching checked out tools: \(error)")
            throw ToolTrackingError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Batch Operations
    
    /// Check out multiple tools to a user in a single transaction
    func batchCheckOutTools(_ tools: [Tool], to userId: UUID, notes: String? = nil, location: String? = nil) async throws -> (tools: [Tool], message: String) {
        print("ToolTrackingService: Batch checking out \(tools.count) tools to user: \(userId)")
        
        guard !tools.isEmpty else { return ([], "No tools to check out") }
        
        // Check if user is clocked in before allowing checkout
        let isClockedIn = await checkIfUserIsClockedIn(userId: userId)
        guard isClockedIn else {
            throw ToolTrackingError.unauthorizedAccess("You must be clocked in to check out tools")
        }
        
        // Get current project from ClockInOutManager
        let currentProject = await MainActor.run {
            ClockInOutManager.shared.currentProject
        }
        
        var updatedTools: [Tool] = []
        var toolLogs: [ToolLog] = []
        
        // Prepare all updates
        for tool in tools {
            var updatedTool = tool
            updatedTool.status = .checkedOut
            updatedTool.assignedTo = userId
            updatedTools.append(updatedTool)
            
            let checkoutLog = ToolLog(
                toolId: tool.id,
                userId: userId,
                action: .checkOut,
                notes: notes,
                location: location,
                projectId: currentProject?.id,
                projectName: currentProject?.name
            )
            toolLogs.append(checkoutLog)
        }
        
        do {
            // Update all tools
            for updatedTool in updatedTools {
                let toolUpdate = ToolUpdate(
                    status: updatedTool.status,
                    assignedTo: updatedTool.assignedTo
                )
                
                _ = try await supabase.from("tools")
                    .update(toolUpdate)
                    .eq("id", value: updatedTool.id.uuidString)
                    .execute()
            }
            
            // Add all logs
            let logInserts = toolLogs.map { ToolLogInsert(from: $0) }
            _ = try await supabase.from("tool_logs")
                .insert(logInserts)
                .execute()
            
            // Get total tools count for user
            let totalUserTools = try await fetchToolsCheckedOut(by: userId)
            let totalCount = totalUserTools.count
            
            let message = "✅ Successfully checked out \(tools.count) tools. You now have \(totalCount) tools total."
            
            print("ToolTrackingService: Successfully batch checked out \(tools.count) tools")
            return (updatedTools, message)
            
        } catch {
            print("ToolTrackingService: Error in batch checkout: \(error)")
            throw ToolTrackingError.updateFailed("Batch checkout failed: \(error.localizedDescription)")
        }
    }
    
    /// Check in multiple tools from a user in a single transaction
    func batchCheckInTools(_ tools: [Tool], by userId: UUID, notes: String? = nil, location: String? = nil) async throws -> (tools: [Tool], message: String) {
        print("ToolTrackingService: Batch checking in \(tools.count) tools by user: \(userId)")
        
        guard !tools.isEmpty else { return ([], "No tools to check in") }
        
        // Get current project from ClockInOutManager
        let currentProject = await MainActor.run {
            ClockInOutManager.shared.currentProject
        }
        
        var updatedTools: [Tool] = []
        var toolLogs: [ToolLog] = []
        
        // Prepare all updates
        for tool in tools {
            var updatedTool = tool
            updatedTool.status = .available
            updatedTool.assignedTo = nil
            updatedTools.append(updatedTool)
            
            let checkinLog = ToolLog(
                toolId: tool.id,
                userId: userId,
                action: .checkIn,
                notes: notes,
                location: location,
                projectId: currentProject?.id,
                projectName: currentProject?.name
            )
            toolLogs.append(checkinLog)
        }
        
        do {
            // Update all tools
            for updatedTool in updatedTools {
                let toolUpdate = ToolUpdate(
                    status: updatedTool.status,
                    assignedTo: updatedTool.assignedTo
                )
                
                _ = try await supabase.from("tools")
                    .update(toolUpdate)
                    .eq("id", value: updatedTool.id.uuidString)
                    .execute()
            }
            
            // Add all logs
            let logInserts = toolLogs.map { ToolLogInsert(from: $0) }
            _ = try await supabase.from("tool_logs")
                .insert(logInserts)
                .execute()
            
            // Get remaining tools count for user
            let remainingUserTools = try await fetchToolsCheckedOut(by: userId)
            let remainingCount = remainingUserTools.count
            
            let message = remainingCount > 0 
                ? "✅ Successfully returned \(tools.count) tools. You have \(remainingCount) tools remaining."
                : "✅ Successfully returned \(tools.count) tools. All tools returned!"
            
            print("ToolTrackingService: Successfully batch checked in \(tools.count) tools")
            return (updatedTools, message)
            
        } catch {
            print("ToolTrackingService: Error in batch checkin: \(error)")
            throw ToolTrackingError.updateFailed("Batch checkin failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Helper Methods
    
    /// Get current user ID safely
    private func getCurrentUserId() async -> UUID {
        // Access AuthManager on the main actor
        return await MainActor.run {
            if let currentUser = AuthManager.shared.currentUser {
                return currentUser.id
            } else {
                // Return a placeholder UUID if no user is logged in
                print("Warning: No current user found, using placeholder UUID")
                return UUID()
            }
        }
    }
    
    /// Generate QR code for a tool
    func generateQRCode(for tool: Tool) -> String {
        return tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
    }
    
    /// Check if a user is clocked in
    private func checkIfUserIsClockedIn(userId: UUID) async -> Bool {
        // Check if this is the current user and if they're clocked in
        let currentUser = await getCurrentUserId()
        
        // Only check clock-in status for the current user
        // (Other users' clock-in status would require additional database queries)
        if userId == currentUser {
            return await MainActor.run {
                ClockInOutManager.shared.isClockedIn
            }
        }
        
        // For other users (admin operations, etc.), we could implement
        // a database check here if needed. For now, allow it.
        return true
    }
}

// MARK: - Tool Tracking Errors
enum ToolTrackingError: LocalizedError {
    case fetchFailed(String)
    case addFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case logFailed(String)
    case invalidData
    case toolNotFound
    case toolAlreadyCheckedOut
    case toolNotCheckedOut
    case unauthorizedAccess(String)
    
    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch tools: \(message)"
        case .addFailed(let message):
            return "Failed to add tool: \(message)"
        case .updateFailed(let message):
            return "Failed to update tool: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete tool: \(message)"
        case .logFailed(let message):
            return "Failed to log tool action: \(message)"
        case .invalidData:
            return "Invalid tool data received"
        case .toolNotFound:
            return "Tool not found"
        case .toolAlreadyCheckedOut:
            return "Tool is already checked out"
        case .toolNotCheckedOut:
            return "Tool is not currently checked out"
        case .unauthorizedAccess(let message):
            return "You don't have permission to perform this action: \(message)"
        }
    }
} 
