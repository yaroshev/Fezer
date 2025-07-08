import Foundation

// MARK: - SupplyLog Model
struct SupplyLog: Identifiable, Codable {
    let id: UUID
    let toolId: UUID // Keep property names from duplicated code
    let userId: UUID
    var action: SupplyAction
    var notes: String?
    var location: String?
    let timestamp: Date
    let projectId: UUID?
    var projectName: String?
    
    // MARK: - Computed Helpers
    var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }
    
    var actionDescription: String { action.displayName }
    
    var locationDisplay: String {
        if let projectName = projectName {
            return projectName
        } else if let location = location {
            return location
        } else {
            return "Unknown Location"
        }
    }
    
    init(
        id: UUID = UUID(),
        toolId: UUID,
        userId: UUID,
        action: SupplyAction,
        notes: String? = nil,
        location: String? = nil,
        timestamp: Date = Date(),
        projectId: UUID? = nil,
        projectName: String? = nil
    ) {
        self.id = id
        self.toolId = toolId
        self.userId = userId
        self.action = action
        self.notes = notes
        self.location = location
        self.timestamp = timestamp
        self.projectId = projectId
        self.projectName = projectName
    }
}

// MARK: - Supply Action Enum
enum SupplyAction: String, Codable, CaseIterable {
    case checkOut = "check_out"
    case checkIn = "check_in"
    case transfer = "transfer"
    case maintenance = "maintenance"
    case lost = "lost"
    case found = "found"
    case created = "created"
    case updated = "updated"
    
    var displayName: String {
        switch self {
        case .checkOut: return "Checked Out"
        case .checkIn: return "Checked In"
        case .transfer: return "Transferred"
        case .maintenance: return "Maintenance"
        case .lost: return "Reported Lost"
        case .found: return "Found"
        case .created: return "Created"
        case .updated: return "Updated"
        }
    }
    
    var icon: String {
        switch self {
        case .checkOut: return "arrow.up.circle"
        case .checkIn: return "arrow.down.circle"
        case .transfer: return "arrow.left.arrow.right.circle"
        case .maintenance: return "wrench.circle"
        case .lost: return "exclamationmark.triangle"
        case .found: return "checkmark.circle"
        case .created: return "plus.circle"
        case .updated: return "pencil.circle"
        }
    }
    
    var color: String {
        switch self {
        case .checkOut: return "orange"
        case .checkIn: return "green"
        case .transfer: return "blue"
        case .maintenance: return "red"
        case .lost: return "black"
        case .found: return "green"
        case .created: return "blue"
        case .updated: return "gray"
        }
    }
} 