import Foundation
import Combine

@MainActor
class SuppliesService: ObservableObject {
    static let shared = SuppliesService()
    
    @Published var supplies: [Supply] = []
    @Published var stats: SupplyStats?
    @Published var insights: [SupplyInsight] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let userDefaults = UserDefaults.standard
    private let suppliesKey = "cached_supplies"
    private let projectManager = ProjectManager.shared
    
    private init() {
        loadCachedSupplies()
        
        // Load real projects first, then supplies
        Task {
            await projectManager.loadProjects()
            if supplies.isEmpty {
                await initializeWithRealData()
            }
        }
    }
    
    // MARK: - Core Operations
    
    func refreshSupplies() async {
        isLoading = true
        
        // Simulate API call with delay
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        calculateStats()
        generateInsights()
        cacheSupplies()
        
        isLoading = false
    }
    
    func addSupply(_ supply: Supply) {
        supplies.append(supply)
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    func updateSupply(_ supply: Supply) {
        if let index = supplies.firstIndex(where: { $0.id == supply.id }) {
            supplies[index] = supply
            calculateStats()
            generateInsights()
            cacheSupplies()
        }
    }
    
    func deleteSupply(_ supply: Supply) {
        supplies.removeAll { $0.id == supply.id }
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // NEW: Remove allocation from a specific project
    func removeAllocation(supplyId: UUID, allocationId: UUID) {
        guard let supplyIndex = supplies.firstIndex(where: { $0.id == supplyId }) else { return }
        
        if let allocationIndex = supplies[supplyIndex].projectAllocations.firstIndex(where: { $0.id == allocationId }) {
            let removedAllocation = supplies[supplyIndex].projectAllocations.remove(at: allocationIndex)
            supplies[supplyIndex].reservedQuantity -= removedAllocation.allocatedQuantity
        }
        
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // NEW: Update supply quantities and details
    func updateSupplyQuantity(supplyId: UUID, newTotalQuantity: Double) {
        guard let supplyIndex = supplies.firstIndex(where: { $0.id == supplyId }) else { return }
        
        supplies[supplyIndex].totalQuantity = newTotalQuantity
        supplies[supplyIndex].lastUpdated = Date()
        
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // NEW: Update entire supply
    func updateSupply(supplyId: UUID, name: String, category: SupplyCategory, unit: SupplyUnit, totalQuantity: Double, costPerUnit: Double, reorderLevel: Double, supplier: String?, notes: String?) {
        guard let supplyIndex = supplies.firstIndex(where: { $0.id == supplyId }) else { return }
        
        supplies[supplyIndex].name = name
        supplies[supplyIndex].category = category
        supplies[supplyIndex].unit = unit
        supplies[supplyIndex].totalQuantity = totalQuantity
        supplies[supplyIndex].costPerUnit = costPerUnit
        supplies[supplyIndex].reorderLevel = reorderLevel
        supplies[supplyIndex].supplier = supplier?.isEmpty == true ? nil : supplier
        supplies[supplyIndex].notes = notes?.isEmpty == true ? nil : notes
        supplies[supplyIndex].lastUpdated = Date()
        
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // NEW: Bulk delete supplies
    func deleteSupplies(_ suppliesIds: Set<UUID>) {
        supplies.removeAll { suppliesIds.contains($0.id) }
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // MARK: - Usage Tracking
    
    func updateUsage(supplyId: UUID, projectId: UUID, usedQuantity: Double) {
        guard let supplyIndex = supplies.firstIndex(where: { $0.id == supplyId }) else { return }
        
        if let allocationIndex = supplies[supplyIndex].projectAllocations.firstIndex(where: { $0.projectId == projectId }) {
            supplies[supplyIndex].projectAllocations[allocationIndex].usedQuantity += usedQuantity
        }
        
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    func allocateToProject(supplyId: UUID, projectId: UUID, quantity: Double) {
        guard let supplyIndex = supplies.firstIndex(where: { $0.id == supplyId }) else { return }
        guard let project = projectManager.getProject(by: projectId) else { 
            errorMessage = "Project not found"
            return 
        }
        
        let allocation = ProjectAllocation(
            projectId: projectId,
            projectName: project.name,
            allocatedQuantity: quantity
        )
        
        supplies[supplyIndex].projectAllocations.append(allocation)
        supplies[supplyIndex].reservedQuantity += quantity
        
        calculateStats()
        generateInsights()
        cacheSupplies()
    }
    
    // NEW: Get available active projects for allocation
    func getAvailableProjects() -> [Project] {
        return projectManager.projects.filter { $0.isActive }
    }
    
    // NEW: Smart allocation suggestions based on project needs
    func suggestAllocations(for supply: Supply) -> [Project] {
        let activeProjects = getAvailableProjects()
        
        // Smart logic: suggest projects that might need this category of supply
        return activeProjects.filter { project in
            // If this supply category is already allocated to a project, prioritize similar projects
            let hasRelatedAllocations = supplies.contains { otherSupply in
                otherSupply.category == supply.category && 
                otherSupply.projectAllocations.contains { $0.projectId == project.id }
            }
            return hasRelatedAllocations || activeProjects.count <= 3 // Show all if few projects
        }
    }
    
    // MARK: - Analytics & Insights
    
    private func calculateStats() {
        let totalValue = supplies.reduce(0) { $0 + $1.totalCost }
        let totalItems = supplies.count
        let needReorderCount = supplies.filter { $0.needsReorder }.count
        let avgUtilization = supplies.isEmpty ? 0 : supplies.reduce(0) { $0 + $1.utilizationRate } / Double(supplies.count)
        
        // Break down complex expression for Swift compiler
        let groupedSupplies = Dictionary(grouping: supplies, by: { $0.category })
        let mappedStats = groupedSupplies.map { category, supplies in
            CategoryStat(
                category: category,
                value: supplies.reduce(0) { $0 + $1.totalCost },
                count: supplies.count,
                utilizationRate: supplies.isEmpty ? 0 : supplies.reduce(0) { $0 + $1.utilizationRate } / Double(supplies.count)
            )
        }
        let categoryStats = mappedStats.sorted { $0.value > $1.value }
        
        stats = SupplyStats(
            totalValue: totalValue,
            totalItems: totalItems,
            needReorderCount: needReorderCount,
            utilizationRate: avgUtilization,
            topCategories: Array(categoryStats.prefix(3)),
            insights: insights
        )
    }
    
    private func generateInsights() {
        var newInsights: [SupplyInsight] = []
        let activeProjects = projectManager.projects.filter { $0.isActive }
        
        for supply in supplies {
            // Critical reorder alerts (HIGH priority)
            if supply.needsReorder {
                let remainingDays = estimateRemainingDays(for: supply)
                let message = remainingDays > 0 
                    ? "Only \(Int(supply.availableQuantity)) \(supply.unit.rawValue) left - ~\(remainingDays) days remaining"
                    : "Out of stock! Order immediately"
                
                newInsights.append(SupplyInsight(
                    supply: supply,
                    insightType: .reorderSoon,
                    message: message,
                    priority: supply.availableQuantity == 0 ? .high : .medium,
                    actionable: true
                ))
            }
            
            // Project-specific waste detection
            for allocation in supply.projectAllocations {
                if allocation.usagePercentage < 0.3 && allocation.allocatedQuantity > 10 {
                    if let project = projectManager.getProject(by: allocation.projectId) {
                        newInsights.append(SupplyInsight(
                            supply: supply,
                            insightType: .wasteAlert,
                            message: "\(project.name): Only using \(Int(allocation.usagePercentage * 100))% of allocated \(supply.name)",
                            priority: .medium,
                            actionable: true
                        ))
                    }
                }
            }
            
            // Cross-project optimization
            if supply.projectAllocations.count > 1 {
                let totalWaste = supply.projectAllocations.reduce(0) { sum, allocation in
                    sum + allocation.remainingQuantity
                }
                if totalWaste > supply.totalQuantity * 0.3 {
                    newInsights.append(SupplyInsight(
                        supply: supply,
                        insightType: .costOptimization,
                        message: "\(Int(totalWaste)) \(supply.unit.rawValue) unused across projects - reallocate to save $\(Int(totalWaste * supply.costPerUnit))",
                        priority: .medium,
                        actionable: true
                    ))
                }
            }
            
            // Efficient usage recognition
            if supply.utilizationRate > 0.8 && supply.utilizationRate < 0.95 {
                newInsights.append(SupplyInsight(
                    supply: supply,
                    insightType: .efficientUsage,
                    message: "Excellent optimization (\(Int(supply.utilizationRate * 100))%) across \(supply.projectAllocations.count) projects",
                    priority: .low,
                    actionable: false
                ))
            }
            
            // Bulk ordering opportunities (smart calculations)
            if supply.costPerUnit > 0 && supply.totalQuantity > 50 && activeProjects.count > 1 {
                let projectedNeed = estimateProjectedNeed(for: supply, across: activeProjects)
                let bulkSavings = projectedNeed * supply.costPerUnit * 0.15
                
                if bulkSavings > 100 {
                    newInsights.append(SupplyInsight(
                        supply: supply,
                        insightType: .costOptimization,
                        message: "Order \(Int(projectedNeed)) more \(supply.unit.rawValue) for \(activeProjects.count) active projects - save $\(Int(bulkSavings))",
                        priority: .medium,
                        actionable: true
                    ))
                }
            }
        }
        
        insights = newInsights.sorted { 
            if $0.priority.hashValue != $1.priority.hashValue {
                return $0.priority.hashValue > $1.priority.hashValue
            }
            return $0.actionable && !$1.actionable
        }
    }
    
    // MARK: - Smart Analytics Helpers
    
    private func estimateRemainingDays(for supply: Supply) -> Int {
        let totalUsed = supply.projectAllocations.reduce(0) { $0 + $1.usedQuantity }
        guard supply.projectAllocations.count > 0 && totalUsed > 0 else { return 0 }
        
        let avgDailyUsage = totalUsed / Double(supply.projectAllocations.count * 30) // Assume 30-day usage period
        return avgDailyUsage > 0 ? Int(supply.availableQuantity / avgDailyUsage) : 0
    }
    
    private func estimateProjectedNeed(for supply: Supply, across projects: [Project]) -> Double {
        let currentUsageRate = supply.utilizationRate
        let unallocatedProjects = projects.filter { project in
            !supply.projectAllocations.contains { $0.projectId == project.id }
        }
        
        // Estimate need based on current usage patterns and unallocated projects
        let baseNeedPerProject = supply.totalQuantity / max(1, Double(supply.projectAllocations.count))
        return Double(unallocatedProjects.count) * baseNeedPerProject * currentUsageRate
    }
    
    // MARK: - Data Persistence
    
    private func cacheSupplies() {
        if let encoded = try? JSONEncoder().encode(supplies) {
            userDefaults.set(encoded, forKey: suppliesKey)
        }
    }
    
    private func loadCachedSupplies() {
        if let data = userDefaults.data(forKey: suppliesKey),
           let decoded = try? JSONDecoder().decode([Supply].self, from: data) {
            supplies = decoded
            calculateStats()
            generateInsights()
        }
    }
    
    // MARK: - Real Data Initialization
    
    private func initializeWithRealData() async {
        guard supplies.isEmpty else { return }
        
        isLoading = true
        
        // Create some starter supplies with REAL project allocations
        var starterSupplies: [Supply] = []
        
        // Get real active projects for allocations
        let activeProjects = projectManager.projects.filter { $0.isActive }
        
        if !activeProjects.isEmpty {
            // Create realistic starter supplies
            starterSupplies = [
                Supply(
                    name: "2x4 Lumber",
                    category: .lumber,
                    unit: .pieces,
                    totalQuantity: 150,
                    reservedQuantity: 0, // Will be calculated after allocations
                    costPerUnit: 3.50,
                    reorderLevel: 50,
                    supplier: "Home Depot"
                ),
                Supply(
                    name: "3\" Wood Screws",
                    category: .fasteners,
                    unit: .boxes,
                    totalQuantity: 25,
                    reservedQuantity: 0,
                    costPerUnit: 12.99,
                    reorderLevel: 10,
                    supplier: "Fastenal"
                ),
                Supply(
                    name: "Portland Cement",
                    category: .concrete,
                    unit: .bags,
                    totalQuantity: 20,
                    reservedQuantity: 0,
                    costPerUnit: 4.25,
                    reorderLevel: 15,
                    supplier: "Concrete Supply Co"
                ),
                Supply(
                    name: "Safety Equipment",
                    category: .safety,
                    unit: .pieces,
                    totalQuantity: 12,
                    reservedQuantity: 0,
                    costPerUnit: 15.50,
                    reorderLevel: 5,
                    supplier: "Safety First"
                )
            ]
            
            // Smart allocation to real projects
            for i in starterSupplies.indices {
                let projectsToAllocate = activeProjects.prefix(min(2, activeProjects.count))
                
                for (index, project) in projectsToAllocate.enumerated() {
                    let allocationQuantity = Double(starterSupplies[i].totalQuantity) * (index == 0 ? 0.6 : 0.3)
                    let usageQuantity = allocationQuantity * Double.random(in: 0.2...0.8)
                    
                    let allocation = ProjectAllocation(
                        projectId: project.id,
                        projectName: project.name,
                        allocatedQuantity: allocationQuantity,
                        usedQuantity: usageQuantity
                    )
                    
                    starterSupplies[i].projectAllocations.append(allocation)
                    starterSupplies[i].reservedQuantity += allocationQuantity
                }
            }
        }
        
        supplies = starterSupplies
        calculateStats()
        generateInsights()
        cacheSupplies()
        
        isLoading = false
    }
    
    // NEW: Initialize supplies for new projects
    func initializeProjectSupplies(for project: Project) {
        // Automatically create basic supply allocations for new projects
        let basicSupplies = ["2x4 Lumber", "Safety Equipment", "3\" Wood Screws"]
        
        for supplyName in basicSupplies {
            if let supply = supplies.first(where: { $0.name == supplyName }) {
                let suggestedQuantity = supply.totalQuantity * 0.1 // 10% allocation suggestion
                
                // Only add if not already allocated to this project
                let alreadyAllocated = supply.projectAllocations.contains { $0.projectId == project.id }
                if !alreadyAllocated && suggestedQuantity > 0 {
                    allocateToProject(supplyId: supply.id, projectId: project.id, quantity: suggestedQuantity)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    func suppliesNeedingAttention() -> [Supply] {
        return supplies.filter { $0.needsReorder || $0.utilizationRate > 0.9 }
    }
    
    func topInsight() -> SupplyInsight? {
        return insights.first { $0.priority == .high } ?? insights.first
    }
    
    func getSupplyUtilizationColor(_ rate: Double) -> String {
        if rate < 0.3 { return "blue" } // Low usage
        if rate < 0.7 { return "green" } // Good usage
        if rate < 0.9 { return "orange" } // High usage
        return "red" // Critical usage
    }
} 