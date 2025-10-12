import Foundation

// MARK: - Tools Manager Service
class ToolsManagerService: ObservableObject {
    static let shared = ToolsManagerService()
    
    private init() {}
    
    // MARK: - Tool Organization
    
    func organizeToolsByProject(_ tools: [Tool]) -> [ProjectToolsGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.projectName ?? "Unassigned"
        }
        
        return grouped.map { projectName, projectTools in
            ProjectToolsGroup(
                projectName: projectName,
                tools: projectTools.sorted { $0.name < $1.name },
                totalValue: projectTools.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }.sorted { $0.projectName < $1.projectName }
    }
    
    func organizeToolsByCategory(_ tools: [Tool]) -> [CategoryToolsGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.category ?? "Uncategorized"
        }
        
        return grouped.map { categoryName, categoryTools in
            CategoryToolsGroup(
                categoryName: categoryName,
                tools: categoryTools.sorted { $0.name < $1.name },
                totalValue: categoryTools.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }.sorted { $0.categoryName < $1.categoryName }
    }
    
    func organizeToolsByStatus(_ tools: [Tool]) -> [StatusToolsGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.status
        }
        
        return ToolStatus.allCases.compactMap { status in
            guard let statusTools = grouped[status], !statusTools.isEmpty else { return nil }
            return StatusToolsGroup(
                status: status,
                tools: statusTools.sorted { $0.name < $1.name },
                totalValue: statusTools.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }
    }
    
    // MARK: - Tool Filtering
    
    func filterTools(_ tools: [Tool], with filterState: ToolsFilterState) -> [Tool] {
        return tools.filter { tool in
            // Search text filter
            let matchesSearch = filterState.searchText.isEmpty ||
                tool.name.localizedCaseInsensitiveContains(filterState.searchText) ||
                (tool.category?.localizedCaseInsensitiveContains(filterState.searchText) ?? false) ||
                (tool.serialNumber?.localizedCaseInsensitiveContains(filterState.searchText) ?? false) ||
                (tool.projectName?.localizedCaseInsensitiveContains(filterState.searchText) ?? false)
            
            // Status filter
            let matchesStatus = filterState.selectedStatuses.contains(tool.status)
            
            return matchesSearch && matchesStatus
        }
    }
    
    // MARK: - Tool Statistics
    
    func calculateToolsStats(from tools: [Tool]) -> ToolsStats {
        let totalValue = tools.compactMap { $0.purchasePrice }.reduce(0, +)
        let toolsNeedingAttention = tools.filter { tool in
            tool.status == .maintenance || tool.status == .lost
        }
        
        let statusCounts = Dictionary(grouping: tools) { $0.status }
            .mapValues { $0.count }
        
        return ToolsStats(
            totalTools: tools.count,
            totalValue: totalValue,
            toolsNeedingAttention: toolsNeedingAttention.count,
            availableTools: statusCounts[.available] ?? 0,
            checkedOutTools: statusCounts[.checkedOut] ?? 0,
            maintenanceTools: statusCounts[.maintenance] ?? 0,
            lostTools: statusCounts[.lost] ?? 0
        )
    }
    
    // MARK: - Batch Operations
    
    func moveToolsToProject(_ toolIds: Set<UUID>, to projectId: UUID?, tools: inout [Tool]) async throws {
        let toolService = ToolTrackingService.shared
        let projectManager = await ProjectManager.shared
        
        // Get project information if projectId is provided
        var targetProject: Project?
        if let projectId = projectId {
            targetProject = await projectManager.getProject(by: projectId)
        }
        
        for toolId in toolIds {
            if let index = tools.firstIndex(where: { $0.id == toolId }) {
                var updatedTool = tools[index]
                updatedTool.projectId = projectId
                
                // Update project information locally
                if let project = targetProject {
                    updatedTool.projectName = project.name
                    updatedTool.projectLocation = project.location
                } else {
                    updatedTool.projectName = nil
                    updatedTool.projectLocation = nil
                }
                
                // Update in database
                _ = try await toolService.updateTool(updatedTool)
                
                // Update local array
                tools[index] = updatedTool
            }
        }
    }
    
    func updateToolsStatus(_ toolIds: Set<UUID>, to status: ToolStatus, tools: inout [Tool]) async throws {
        let toolService = ToolTrackingService.shared
        
        for toolId in toolIds {
            if let index = tools.firstIndex(where: { $0.id == toolId }) {
                var updatedTool = tools[index]
                updatedTool.status = status
                
                // Update in database
                _ = try await toolService.updateTool(updatedTool)
                
                // Update local array
                tools[index] = updatedTool
            }
        }
    }
}

// MARK: - Supporting Models

struct ProjectToolsGroup: Identifiable {
    let id = UUID()
    let projectName: String
    let tools: [Tool]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct CategoryToolsGroup: Identifiable {
    let id = UUID()
    let categoryName: String
    let tools: [Tool]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct StatusToolsGroup: Identifiable {
    let id = UUID()
    let status: ToolStatus
    let tools: [Tool]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct ToolsStats {
    let totalTools: Int
    let totalValue: Double
    let toolsNeedingAttention: Int
    let availableTools: Int
    let checkedOutTools: Int
    let maintenanceTools: Int
    let lostTools: Int
    
    var formattedTotalValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
} 
