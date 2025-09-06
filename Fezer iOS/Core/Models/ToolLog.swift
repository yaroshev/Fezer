import Foundation

// MARK: - ToolLog Model (Main App Model)
struct ToolLog: Identifiable, Codable {
    let id: UUID
    let toolId: UUID
    let userId: UUID
    var action: ToolAction
    var notes: String?
    var location: String?
    let timestamp: Date
    let projectId: UUID?
    var projectName: String?
    
    // Computed properties
    var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }
    
    var actionDescription: String {
        return action.displayName
    }
    
    var locationDisplay: String {
        if let projectName = projectName {
            return projectName
        } else if let location = location {
            return location
        } else {
            return "Unknown Location"
        }
    }
    
    init(id: UUID = UUID(), toolId: UUID, userId: UUID, action: ToolAction, notes: String? = nil, location: String? = nil, timestamp: Date = Date(), projectId: UUID? = nil, projectName: String? = nil) {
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

// MARK: - Tool Action Enum
enum ToolAction: String, Codable, CaseIterable {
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
        case .checkOut:
            return "Checked Out"
        case .checkIn:
            return "Checked In"
        case .transfer:
            return "Transferred"
        case .maintenance:
            return "Maintenance"
        case .lost:
            return "Reported Lost"
        case .found:
            return "Found"
        case .created:
            return "Created"
        case .updated:
            return "Updated"
        }
    }
    
    var icon: String {
        switch self {
        case .checkOut:
            return "arrow.up.circle"
        case .checkIn:
            return "arrow.down.circle"
        case .transfer:
            return "arrow.left.arrow.right.circle"
        case .maintenance:
            return "wrench.circle"
        case .lost:
            return "exclamationmark.triangle"
        case .found:
            return "checkmark.circle"
        case .created:
            return "plus.circle"
        case .updated:
            return "pencil.circle"
        }
    }
    
    var color: String {
        switch self {
        case .checkOut:
            return "orange"
        case .checkIn:
            return "green"
        case .transfer:
            return "blue"
        case .maintenance:
            return "red"
        case .lost:
            return "black"
        case .found:
            return "green"
        case .created:
            return "blue"
        case .updated:
            return "gray"
        }
    }
}

// MARK: - Database Response Models (for Supabase)
struct ToolLogResponse: Codable {
    let id: String
    let tool_id: String
    let user_id: String
    let action: String?
    let notes: String?
    let location: String?
    let timestamp: String
    let project_id: String?
    
    // Convert to main ToolLog model
    func toToolLog() -> ToolLog? {
        guard let logId = UUID(uuidString: id),
              let toolUUID = UUID(uuidString: tool_id),
              let userUUID = UUID(uuidString: user_id) else { return nil }
        
        let toolAction = ToolAction(rawValue: action ?? "updated") ?? .updated
        let logTimestamp = ISO8601DateFormatter().date(from: timestamp) ?? Date()
        let projectUUID = project_id != nil ? UUID(uuidString: project_id!) : nil
        
        return ToolLog(
            id: logId,
            toolId: toolUUID,
            userId: userUUID,
            action: toolAction,
            notes: notes,
            location: location,
            timestamp: logTimestamp,
            projectId: projectUUID
        )
    }
}

// MARK: - Tool Log with Project Response
struct ToolLogWithProjectResponse: Codable {
    let id: String
    let tool_id: String
    let user_id: String
    let action: String?
    let notes: String?
    let location: String?
    let timestamp: String
    let project_id: String?
    let projects: ProjectInfo?
    
    struct ProjectInfo: Codable {
        let name: String
    }
    
    // Convert to main ToolLog model
    func toToolLog() -> ToolLog? {
        guard let logId = UUID(uuidString: id),
              let toolUUID = UUID(uuidString: tool_id),
              let userUUID = UUID(uuidString: user_id) else { return nil }
        
        let toolAction = ToolAction(rawValue: action ?? "updated") ?? .updated
        let logTimestamp = ISO8601DateFormatter().date(from: timestamp) ?? Date()
        let projectUUID = project_id != nil ? UUID(uuidString: project_id!) : nil
        
        return ToolLog(
            id: logId,
            toolId: toolUUID,
            userId: userUUID,
            action: toolAction,
            notes: notes,
            location: location,
            timestamp: logTimestamp,
            projectId: projectUUID,
            projectName: projects?.name
        )
    }
}

// MARK: - Database Insert Model
struct ToolLogInsert: Codable {
    let id: String
    let tool_id: String
    let user_id: String
    let action: String
    let notes: String?
    let location: String?
    let timestamp: String
    let project_id: String?
    
    init(from toolLog: ToolLog) {
        self.id = toolLog.id.uuidString
        self.tool_id = toolLog.toolId.uuidString
        self.user_id = toolLog.userId.uuidString
        self.action = toolLog.action.rawValue
        self.notes = toolLog.notes
        self.location = toolLog.location
        self.timestamp = ISO8601DateFormatter().string(from: toolLog.timestamp)
        self.project_id = toolLog.projectId?.uuidString
    }
}

// MARK: - ToolLog Extensions
extension ToolLog {
    // Create a sample log for testing
    static func sample(toolId: UUID, userId: UUID) -> ToolLog {
        return ToolLog(
            toolId: toolId,
            userId: userId,
            action: .checkOut,
            notes: "Sample checkout for testing",
            location: "Main Office"
        )
    }
    
    // Create multiple sample logs
    static func sampleLogs(toolId: UUID, userId: UUID) -> [ToolLog] {
        return [
            ToolLog(toolId: toolId, userId: userId, action: .created, notes: "Tool added to inventory"),
            ToolLog(toolId: toolId, userId: userId, action: .checkOut, notes: "Checked out for project", location: "Job Site A"),
            ToolLog(toolId: toolId, userId: userId, action: .checkIn, notes: "Returned after use", location: "Main Office")
        ]
    }
} 