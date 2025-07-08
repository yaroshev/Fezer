import Foundation

// MARK: - Supply Status Enum
enum SupplyStatus: String, Codable, CaseIterable {
    case available = "available"
    case checkedOut = "checked-out"
    case maintenance = "maintenance"
    case lost = "lost"
    
    var displayName: String {
        switch self {
        case .available: return "Available"
        case .checkedOut: return "Checked Out"
        case .maintenance: return "Maintenance"
        case .lost: return "Lost"
        }
    }
    
    var color: String {
        switch self {
        case .available: return "green"
        case .checkedOut: return "orange"
        case .maintenance: return "red"
        case .lost: return "black"
        }
    }
}

// MARK: - Supply Model
struct Supply: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var qrCode: String?
    var status: SupplyStatus
    var category: String?
    var purchasePrice: Double?
    var serialNumber: String?
    var projectId: UUID?
    var createdAt: Date
    // Project meta (denormalised)
    var projectName: String?
    var projectLocation: String?
    // For supplies, we may track which user is responsible (optional)
    var assignedTo: UUID?
    
    init(
        id: UUID = UUID(),
        name: String,
        qrCode: String? = nil,
        status: SupplyStatus = .available,
        category: String? = nil,
        purchasePrice: Double? = nil,
        serialNumber: String? = nil,
        projectId: UUID? = nil,
        createdAt: Date = Date(),
        projectName: String? = nil,
        projectLocation: String? = nil,
        assignedTo: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.qrCode = qrCode
        self.status = status
        self.category = category
        self.purchasePrice = purchasePrice
        self.serialNumber = serialNumber
        self.projectId = projectId
        self.createdAt = createdAt
        self.projectName = projectName
        self.projectLocation = projectLocation
        self.assignedTo = assignedTo
    }
}

// MARK: - Convenience "sample" helpers (used in previews)
extension Supply {
    // Formatted price helper used in UI
    var formattedPrice: String {
        guard let price = purchasePrice else { return "$0.00" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: price)) ?? "$\(price)"
    }
    
    static func sample() -> Supply {
        return Supply(name: "Sample Adhesive", qrCode: "SPLY-001", category: "Consumables", purchasePrice: 10.0)
    }
    static func sampleSupplies() -> [Supply] {
        return [sample(), Supply(name: "Sample Screws", category: "Fasteners", purchasePrice: 5.0)]
    }
    
    // Display helpers
    var displayProjectInfo: String {
        if let projectName = projectName { return projectName }
        return "No Project"
    }
} 