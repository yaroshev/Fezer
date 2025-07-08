import Foundation

// MARK: - Tool Model (Main App Model)
struct Tool: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var qrCode: String?
    var status: ToolStatus
    var assignedTo: UUID?
    var category: String?
    var purchasePrice: Double?
    var serialNumber: String?
    var projectId: UUID?
    let createdAt: Date
    
    // Project information (loaded separately)
    var projectName: String?
    var projectLocation: String?
    
    // Computed properties
    var isAvailable: Bool {
        return status == .available
    }
    
    var isCheckedOut: Bool {
        return status == .checkedOut
    }
    
    var formattedPrice: String {
        guard let price = purchasePrice else { return "N/A" }
        return String(format: "$%.2f", price)
    }
    
    var displayProjectInfo: String {
        if let projectName = projectName {
            if let location = projectLocation {
                return "\(projectName) • \(location)"
            } else {
                return projectName
            }
        }
        return "No Project Assigned"
    }
    
    init(id: UUID = UUID(), name: String, qrCode: String? = nil, status: ToolStatus = .available, assignedTo: UUID? = nil, category: String? = nil, purchasePrice: Double? = nil, serialNumber: String? = nil, projectId: UUID? = nil, createdAt: Date = Date(), projectName: String? = nil, projectLocation: String? = nil) {
        self.id = id
        self.name = name
        self.qrCode = qrCode
        self.status = status
        self.assignedTo = assignedTo
        self.category = category
        self.purchasePrice = purchasePrice
        self.serialNumber = serialNumber
        self.projectId = projectId
        self.createdAt = createdAt
        self.projectName = projectName
        self.projectLocation = projectLocation
    }
}

// MARK: - Tool Status Enum
enum ToolStatus: String, Codable, CaseIterable {
    case available = "available"
    case checkedOut = "checked-out"
    case maintenance = "maintenance"
    case lost = "lost"
    
    var displayName: String {
        switch self {
        case .available:
            return "Available"
        case .checkedOut:
            return "Checked Out"
        case .maintenance:
            return "Maintenance"
        case .lost:
            return "Lost"
        }
    }
    
    var color: String {
        switch self {
        case .available:
            return "green"
        case .checkedOut:
            return "orange"
        case .maintenance:
            return "red"
        case .lost:
            return "black"
        }
    }
}

// MARK: - Database Response Models (for Supabase)
struct ToolResponse: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    
    // Convert to main Tool model
    func toTool() -> Tool? {
        guard let toolId = UUID(uuidString: id) else { return nil }
        
        let assignedToUUID = assigned_to != nil ? UUID(uuidString: assigned_to!) : nil
        let projectUUID = project_id != nil ? UUID(uuidString: project_id!) : nil
        let toolStatus = ToolStatus(rawValue: status ?? "available") ?? .available
        let createdDate = ISO8601DateFormatter().date(from: created_at) ?? Date()
        
        return Tool(
            id: toolId,
            name: name,
            qrCode: qr_code,
            status: toolStatus,
            assignedTo: assignedToUUID,
            category: category,
            purchasePrice: purchase_price,
            serialNumber: serial_number,
            projectId: projectUUID,
            createdAt: createdDate
        )
    }
}

// MARK: - Enhanced Tool Response with Project Info
struct ToolWithProjectResponse: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let projects: ProjectInfo?
    
    struct ProjectInfo: Codable {
        let name: String?
        let location: String?
    }
    
    // Convert to main Tool model with project info
    func toTool() -> Tool? {
        guard let toolId = UUID(uuidString: id) else { return nil }
        
        let assignedToUUID = assigned_to != nil ? UUID(uuidString: assigned_to!) : nil
        let projectUUID = project_id != nil ? UUID(uuidString: project_id!) : nil
        let toolStatus = ToolStatus(rawValue: status ?? "available") ?? .available
        let createdDate = ISO8601DateFormatter().date(from: created_at) ?? Date()
        
        return Tool(
            id: toolId,
            name: name,
            qrCode: qr_code,
            status: toolStatus,
            assignedTo: assignedToUUID,
            category: category,
            purchasePrice: purchase_price,
            serialNumber: serial_number,
            projectId: projectUUID,
            createdAt: createdDate,
            projectName: projects?.name,
            projectLocation: projects?.location
        )
    }
}

// MARK: - Database Insert/Update Models
struct ToolInsert: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    
    init(from tool: Tool) {
        self.id = tool.id.uuidString
        self.name = tool.name
        // Auto-generate a QR code when one is not supplied so the database never stores NULL.
        // Format: "TOOL-<first-8-chars-of-UUID>" (uppercase)
        if let existingCode = tool.qrCode, !existingCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.qr_code = existingCode
        } else {
            let shortId = String(tool.id.uuidString.prefix(8)).uppercased()
            self.qr_code = "TOOL-\(shortId)"
        }
        self.status = tool.status.rawValue
        self.assigned_to = tool.assignedTo?.uuidString
        self.category = tool.category
        self.purchase_price = tool.purchasePrice
        self.serial_number = tool.serialNumber
        self.project_id = tool.projectId?.uuidString
        self.created_at = ISO8601DateFormatter().string(from: tool.createdAt)
    }
}

struct ToolUpdate: Codable {
    let name: String?
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    
    init(name: String? = nil, qrCode: String? = nil, status: ToolStatus? = nil, assignedTo: UUID? = nil, category: String? = nil, purchasePrice: Double? = nil, serialNumber: String? = nil, projectId: UUID? = nil) {
        self.name = name
        self.qr_code = qrCode
        self.status = status?.rawValue
        self.assigned_to = assignedTo?.uuidString
        self.category = category
        self.purchase_price = purchasePrice
        self.serial_number = serialNumber
        self.project_id = projectId?.uuidString
    }
}

// MARK: - Tool Extensions
extension Tool {
    // Create a sample tool for testing
    static func sample() -> Tool {
        return Tool(
            name: "Sample Drill",
            qrCode: "SAMPLE-001",
            status: .available,
            category: "Power Tools",
            purchasePrice: 150.00,
            serialNumber: "SMP-2024-001"
        )
    }
    
    // Create multiple sample tools
    static func sampleTools() -> [Tool] {
        return [
            Tool(name: "Cordless Drill", qrCode: "DRILL-001", status: .available, category: "Power Tools", purchasePrice: 150.00, serialNumber: "DRL-2024-001"),
            Tool(name: "Circular Saw", qrCode: "SAW-002", status: .checkedOut, category: "Power Tools", purchasePrice: 200.00, serialNumber: "SAW-2024-002"),
            Tool(name: "Hammer", qrCode: "HAMMER-003", status: .available, category: "Hand Tools", purchasePrice: 25.00, serialNumber: "HAM-2024-003")
        ]
    }
} 