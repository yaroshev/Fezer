import Foundation

// MARK: - Supply Models

struct Supply: Identifiable, Codable {
    let id: UUID
    var name: String
    var category: SupplyCategory
    var unit: SupplyUnit
    var totalQuantity: Double
    var reservedQuantity: Double // Reserved for specific projects
    var costPerUnit: Double
    var reorderLevel: Double // When to reorder
    var supplier: String?
    var notes: String?
    var lastUpdated: Date
    var projectAllocations: [ProjectAllocation]
    
    // Computed properties for optimization insights
    var availableQuantity: Double {
        return totalQuantity - reservedQuantity
    }
    
    var totalCost: Double {
        return totalQuantity * costPerUnit
    }
    
    var needsReorder: Bool {
        return availableQuantity <= reorderLevel
    }
    
    var utilizationRate: Double {
        guard totalQuantity > 0 else { return 0 }
        return reservedQuantity / totalQuantity
    }
    
    init(id: UUID = UUID(), name: String, category: SupplyCategory, unit: SupplyUnit, totalQuantity: Double = 0, reservedQuantity: Double = 0, costPerUnit: Double = 0, reorderLevel: Double = 0, supplier: String? = nil, notes: String? = nil, lastUpdated: Date = Date(), projectAllocations: [ProjectAllocation] = []) {
        self.id = id
        self.name = name
        self.category = category
        self.unit = unit
        self.totalQuantity = totalQuantity
        self.reservedQuantity = reservedQuantity
        self.costPerUnit = costPerUnit
        self.reorderLevel = reorderLevel
        self.supplier = supplier
        self.notes = notes
        self.lastUpdated = lastUpdated
        self.projectAllocations = projectAllocations
    }
}

struct ProjectAllocation: Identifiable, Codable {
    let id: UUID
    let projectId: UUID
    let projectName: String
    var allocatedQuantity: Double
    var usedQuantity: Double
    let dateAllocated: Date
    
    var remainingQuantity: Double {
        return allocatedQuantity - usedQuantity
    }
    
    var usagePercentage: Double {
        guard allocatedQuantity > 0 else { return 0 }
        return usedQuantity / allocatedQuantity
    }
    
    init(id: UUID = UUID(), projectId: UUID, projectName: String, allocatedQuantity: Double, usedQuantity: Double = 0, dateAllocated: Date = Date()) {
        self.id = id
        self.projectId = projectId
        self.projectName = projectName
        self.allocatedQuantity = allocatedQuantity
        self.usedQuantity = usedQuantity
        self.dateAllocated = dateAllocated
    }
}

enum SupplyCategory: String, CaseIterable, Codable {
    case lumber = "Lumber"
    case fasteners = "Fasteners"
    case concrete = "Concrete"
    case electrical = "Electrical"
    case plumbing = "Plumbing"
    case safety = "Safety"
    case equipment = "Equipment"
    case other = "Other"
    
    var icon: String {
        switch self {
        case .lumber: return "tree.fill"
        case .fasteners: return "bolt.fill"
        case .concrete: return "cube.fill"
        case .electrical: return "bolt.horizontal.fill"
        case .plumbing: return "drop.fill"
        case .safety: return "shield.fill"
        case .equipment: return "wrench.and.screwdriver.fill"
        case .other: return "box.fill"
        }
    }
    
    var color: String {
        switch self {
        case .lumber: return "brown"
        case .fasteners: return "gray"
        case .concrete: return "gray"
        case .electrical: return "yellow"
        case .plumbing: return "blue"
        case .safety: return "orange"
        case .equipment: return "purple"
        case .other: return "secondary"
        }
    }
}

enum SupplyUnit: String, CaseIterable, Codable {
    case pieces = "pcs"
    case feet = "ft"
    case pounds = "lbs"
    case bags = "bags"
    case rolls = "rolls"
    case boxes = "boxes"
    case gallons = "gal"
    case yards = "yd"
    case sheets = "sheets"
    case each = "each"
    
    var displayName: String {
        switch self {
        case .pieces: return "Pieces"
        case .feet: return "Feet"
        case .pounds: return "Pounds"
        case .bags: return "Bags"
        case .rolls: return "Rolls"
        case .boxes: return "Boxes"
        case .gallons: return "Gallons"
        case .yards: return "Yards"
        case .sheets: return "Sheets"
        case .each: return "Each"
        }
    }
}

// MARK: - Usage Insights

struct SupplyInsight {
    let supply: Supply
    let insightType: InsightType
    let message: String
    let priority: InsightPriority
    let actionable: Bool
    
    enum InsightType {
        case overstock
        case understock
        case reorderSoon
        case efficientUsage
        case wasteAlert
        case costOptimization
    }
    
    enum InsightPriority {
        case high
        case medium
        case low
        
        var color: String {
            switch self {
            case .high: return "red"
            case .medium: return "orange"
            case .low: return "green"
            }
        }
    }
}

// MARK: - Summary Stats

struct SupplyStats {
    let totalValue: Double
    let totalItems: Int
    let needReorderCount: Int
    let utilizationRate: Double
    let topCategories: [CategoryStat]
    let insights: [SupplyInsight]
}

struct CategoryStat {
    let category: SupplyCategory
    let value: Double
    let count: Int
    let utilizationRate: Double
} 