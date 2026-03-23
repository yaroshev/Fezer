import Foundation

// MARK: - Supply Log

struct SupplyLog: Identifiable, Codable {
    let id: UUID
    let supplyId: UUID
    let userId: UUID
    var action: SupplyAction
    var quantityDelta: Int?
    var notes: String?
    let timestamp: Date
    let projectId: UUID?
    var projectName: String?

    var formattedTimestamp: String { Formatters.dateTimeShort.string(from: timestamp) }
    var actionDescription: String {
        switch action {
        case .created: return "Created"
        case .restock:
            if let d = quantityDelta, d > 0 { return "Restocked +\(d)" }
            return "Restocked"
        case .consume:
            if let d = quantityDelta, d < 0 { return "Used \(abs(d))" }
            return "Consumed"
        case .updated: return "Updated"
        case .deleted: return "Deleted"
        case .adjust: return "Adjusted"
        }
    }

    var projectDisplay: String { projectName ?? "Unknown" }

    init(
        id: UUID = UUID(),
        supplyId: UUID,
        userId: UUID,
        action: SupplyAction,
        quantityDelta: Int? = nil,
        notes: String? = nil,
        timestamp: Date = Date(),
        projectId: UUID? = nil,
        projectName: String? = nil
    ) {
        self.id = id
        self.supplyId = supplyId
        self.userId = userId
        self.action = action
        self.quantityDelta = quantityDelta
        self.notes = notes
        self.timestamp = timestamp
        self.projectId = projectId
        self.projectName = projectName
    }
}

// MARK: - Supply Action

enum SupplyAction: String, Codable, CaseIterable {
    case created = "created"
    case restock = "restock"
    case consume = "consume"
    case updated = "updated"
    case deleted = "deleted"
    case adjust = "adjust"

    var displayName: String {
        switch self {
        case .created: return "Created"
        case .restock: return "Restocked"
        case .consume: return "Consumed"
        case .updated: return "Updated"
        case .deleted: return "Deleted"
        case .adjust: return "Adjusted"
        }
    }

    var icon: String {
        switch self {
        case .created: return "plus.circle.fill"
        case .restock: return "arrow.up.circle.fill"
        case .consume: return "arrow.down.circle.fill"
        case .updated: return "pencil.circle.fill"
        case .deleted: return "trash.circle.fill"
        case .adjust: return "slider.horizontal.3"
        }
    }

    var colorName: String {
        switch self {
        case .created: return "blue"
        case .restock: return "green"
        case .consume: return "orange"
        case .updated: return "gray"
        case .deleted: return "red"
        case .adjust: return "indigo"
        }
    }
}

// MARK: - Supabase Response

struct SupplyLogResponse: Codable {
    let id: String
    let supply_id: String
    let user_id: String
    let action: String?
    let quantity_delta: Int?
    let notes: String?
    let timestamp: String
    let project_id: String?
    let projects: ProjectRef?

    struct ProjectRef: Codable {
        let name: String?
    }

    func toSupplyLog() -> SupplyLog? {
        guard let logId = UUID(uuidString: id),
              let supplyUUID = UUID(uuidString: supply_id),
              let userUUID = UUID(uuidString: user_id) else { return nil }

        return SupplyLog(
            id: logId,
            supplyId: supplyUUID,
            userId: userUUID,
            action: SupplyAction(rawValue: action ?? "updated") ?? .updated,
            quantityDelta: quantity_delta,
            notes: notes,
            timestamp: Formatters.parseISO8601(timestamp),
            projectId: project_id.flatMap(UUID.init(uuidString:)),
            projectName: projects?.name
        )
    }
}

// MARK: - Supabase Insert

struct SupplyLogInsert: Codable {
    let id: String
    let supply_id: String
    let user_id: String
    let action: String
    let quantity_delta: Int?
    let notes: String?
    let timestamp: String
    let project_id: String?

    init(from log: SupplyLog) {
        self.id = log.id.uuidString
        self.supply_id = log.supplyId.uuidString
        self.user_id = log.userId.uuidString
        self.action = log.action.rawValue
        self.quantity_delta = log.quantityDelta
        self.notes = log.notes
        self.timestamp = Formatters.iso8601.string(from: log.timestamp)
        self.project_id = log.projectId?.uuidString
    }
}
