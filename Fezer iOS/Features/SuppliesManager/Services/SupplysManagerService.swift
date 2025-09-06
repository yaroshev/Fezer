import Foundation

// MARK: - Supplies Manager Service
class SuppliesManagerService: ObservableObject {
    static let shared = SuppliesManagerService()
    
    private init() {}
    
    // MARK: - Supply Organization
    
    func organizeSuppliesByProject(_ tools: [Supply]) -> [ProjectSuppliesGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.projectName ?? "Unassigned"
        }
        
        return grouped.map { projectName, projectSupplies in
            ProjectSuppliesGroup(
                projectName: projectName,
                tools: projectSupplies.sorted { $0.name < $1.name },
                totalValue: projectSupplies.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }.sorted { $0.projectName < $1.projectName }
    }
    
    func organizeSuppliesByCategory(_ tools: [Supply]) -> [CategorySuppliesGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.category ?? "Uncategorized"
        }
        
        return grouped.map { categoryName, categorySupplies in
            CategorySuppliesGroup(
                categoryName: categoryName,
                tools: categorySupplies.sorted { $0.name < $1.name },
                totalValue: categorySupplies.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }.sorted { $0.categoryName < $1.categoryName }
    }
    
    func organizeSuppliesByStatus(_ tools: [Supply]) -> [StatusSuppliesGroup] {
        let grouped = Dictionary(grouping: tools) { tool in
            tool.status
        }
        
        return SupplyStatus.allCases.compactMap { status in
            guard let statusSupplies = grouped[status], !statusSupplies.isEmpty else { return nil }
            return StatusSuppliesGroup(
                status: status,
                tools: statusSupplies.sorted { $0.name < $1.name },
                totalValue: statusSupplies.compactMap { $0.purchasePrice }.reduce(0, +)
            )
        }
    }
    
    // MARK: - Supply Filtering
    
    func filterSupplies(_ tools: [Supply], with filterState: SuppliesFilterState) -> [Supply] {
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
    
    // MARK: - Supply Statistics
    
    func calculateSuppliesStats(from tools: [Supply]) -> SuppliesStats {
        let totalValue = tools.compactMap { $0.purchasePrice }.reduce(0, +)
        let toolsNeedingAttention = tools.filter { tool in
            tool.status == .maintenance || tool.status == .lost
        }
        
        let statusCounts = Dictionary(grouping: tools) { $0.status }
            .mapValues { $0.count }
        
        return SuppliesStats(
            totalSupplies: tools.count,
            totalValue: totalValue,
            toolsNeedingAttention: toolsNeedingAttention.count,
            availableSupplies: statusCounts[.available] ?? 0,
            checkedOutSupplies: statusCounts[.checkedOut] ?? 0,
            maintenanceSupplies: statusCounts[.maintenance] ?? 0,
            lostSupplies: statusCounts[.lost] ?? 0
        )
    }
    
    // MARK: - Batch Operations
    
    func moveSuppliesToProject(_ toolIds: Set<UUID>, to projectId: UUID?, tools: inout [Supply]) async throws {
        let toolService = SupplyTrackingService.shared
        let projectManager = await ProjectManager.shared
        
        // Get project information if projectId is provided
        var targetProject: Project?
        if let projectId = projectId {
            targetProject = await projectManager.getProject(by: projectId)
        }
        
        for toolId in toolIds {
            if let index = tools.firstIndex(where: { $0.id == toolId }) {
                var updatedSupply = tools[index]
                updatedSupply.projectId = projectId
                
                // Update project information locally
                if let project = targetProject {
                    updatedSupply.projectName = project.name
                    updatedSupply.projectLocation = project.location
                } else {
                    updatedSupply.projectName = nil
                    updatedSupply.projectLocation = nil
                }
                
                // Update in database
                _ = try await toolService.updateSupply(updatedSupply)
                
                // Update local array
                tools[index] = updatedSupply
            }
        }
    }
    
    func updateSuppliesStatus(_ toolIds: Set<UUID>, to status: SupplyStatus, tools: inout [Supply]) async throws {
        let toolService = SupplyTrackingService.shared
        
        for toolId in toolIds {
            if let index = tools.firstIndex(where: { $0.id == toolId }) {
                var updatedSupply = tools[index]
                updatedSupply.status = status
                
                // Update in database
                _ = try await toolService.updateSupply(updatedSupply)
                
                // Update local array
                tools[index] = updatedSupply
            }
        }
    }
}

// MARK: - Supporting Models

struct ProjectSuppliesGroup: Identifiable {
    let id = UUID()
    let projectName: String
    let tools: [Supply]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct CategorySuppliesGroup: Identifiable {
    let id = UUID()
    let categoryName: String
    let tools: [Supply]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct StatusSuppliesGroup: Identifiable {
    let id = UUID()
    let status: SupplyStatus
    let tools: [Supply]
    let totalValue: Double
    
    var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
}

struct SuppliesStats {
    let totalSupplies: Int
    let totalValue: Double
    let toolsNeedingAttention: Int
    let availableSupplies: Int
    let checkedOutSupplies: Int
    let maintenanceSupplies: Int
    let lostSupplies: Int
    
    var formattedTotalValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
} 
