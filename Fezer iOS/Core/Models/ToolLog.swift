import Foundation

// MARK: - Tool Log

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

    var formattedTimestamp: String { Formatters.dateTimeShort.string(from: timestamp) }
    var actionDescription: String { action.displayName }

    var locationDisplay: String {
        projectName ?? location ?? "Unknown Location"
    }

    init(
        id: UUID = UUID(),
        toolId: UUID,
        userId: UUID,
        action: ToolAction,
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

// MARK: - Tool Action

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
        case .checkOut: return "arrow.up.right.circle.fill"
        case .checkIn: return "arrow.down.left.circle.fill"
        case .transfer: return "arrow.left.arrow.right.circle.fill"
        case .maintenance: return "wrench.circle.fill"
        case .lost: return "exclamationmark.triangle.fill"
        case .found: return "checkmark.circle.fill"
        case .created: return "plus.circle.fill"
        case .updated: return "pencil.circle.fill"
        }
    }

    var colorName: String {
        switch self {
        case .checkOut: return "orange"
        case .checkIn, .found: return "green"
        case .transfer, .created: return "blue"
        case .maintenance: return "amber"
        case .lost: return "red"
        case .updated: return "gray"
        }
    }
}

// MARK: - Supabase Response

struct ToolLogResponse: Codable {
    let id: String
    let tool_id: String
    let user_id: String
    let action: String?
    let notes: String?
    let location: String?
    let timestamp: String
    let project_id: String?
    let projects: ProjectRef?

    struct ProjectRef: Codable {
        let name: String
    }

    func toToolLog() -> ToolLog? {
        guard let logId = UUID(uuidString: id),
              let toolUUID = UUID(uuidString: tool_id),
              let userUUID = UUID(uuidString: user_id) else { return nil }

        return ToolLog(
            id: logId,
            toolId: toolUUID,
            userId: userUUID,
            action: ToolAction(rawValue: action ?? "updated") ?? .updated,
            notes: notes,
            location: location,
            timestamp: Formatters.parseISO8601(timestamp),
            projectId: project_id.flatMap(UUID.init(uuidString:)),
            projectName: projects?.name
        )
    }
}

// Keep old name available
typealias ToolLogWithProjectResponse = ToolLogResponse

// MARK: - Supabase Insert

struct ToolLogInsert: Codable {
    let id: String
    let tool_id: String
    let user_id: String
    let action: String
    let notes: String?
    let location: String?
    let timestamp: String
    let project_id: String?

    init(from log: ToolLog) {
        self.id = log.id.uuidString
        self.tool_id = log.toolId.uuidString
        self.user_id = log.userId.uuidString
        self.action = log.action.rawValue
        self.notes = log.notes
        self.location = log.location
        self.timestamp = Formatters.iso8601.string(from: log.timestamp)
        self.project_id = log.projectId?.uuidString
    }
}

// MARK: - Samples

extension ToolLog {
    static func sample(toolId: UUID, userId: UUID) -> ToolLog {
        ToolLog(toolId: toolId, userId: userId, action: .checkOut, notes: "Sample checkout", location: "Main Office")
    }
}
