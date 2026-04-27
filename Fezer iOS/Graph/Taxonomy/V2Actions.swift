import Foundation

// ============================================================================
// ACTION ENUMS — View-layer display models for tool and supply events.
// ============================================================================

enum ToolAction: String, Codable, CaseIterable {
    case checkOut = "check_out"
    case checkIn = "check_in"
    case transfer, maintenance, lost, found, created, updated
    case locationRecorded = "location_recorded"

    var displayName: String {
        switch self {
        case .checkOut: "Checked Out"
        case .checkIn: "Checked In"
        case .transfer: "Transferred"
        case .maintenance: "Maintenance"
        case .lost: "Reported Lost"
        case .found: "Found"
        case .created: "Created"
        case .updated: "Updated"
        case .locationRecorded: "Location Set"
        }
    }

    var icon: String {
        switch self {
        case .checkOut: "arrow.up.right.circle.fill"
        case .checkIn: "arrow.down.left.circle.fill"
        case .transfer: "arrow.left.arrow.right.circle.fill"
        case .maintenance: "wrench.circle.fill"
        case .lost: "exclamationmark.triangle.fill"
        case .found: "checkmark.circle.fill"
        case .created: "plus.circle.fill"
        case .updated: "pencil.circle.fill"
        case .locationRecorded: "mappin.and.ellipse"
        }
    }

    var colorName: String {
        switch self {
        case .checkOut: "orange"
        case .checkIn, .found: "green"
        case .transfer, .created: "blue"
        case .maintenance: "amber"
        case .lost: "red"
        case .updated: "gray"
        case .locationRecorded: "blue"
        }
    }

    static func fromEventType(_ type: String) -> ToolAction {
        switch type {
        case EventRecord.checkout: .checkOut
        case EventRecord.checkin: .checkIn
        case EventRecord.transfer: .transfer
        case EventRecord.maintenance: .maintenance
        case EventRecord.stateChange: .updated
        case EventRecord.created: .created
        case EventRecord.updated: .updated
        case EventRecord.locationRecorded: .locationRecorded
        default: .updated
        }
    }

    var eventType: String {
        switch self {
        case .checkOut: EventRecord.checkout
        case .checkIn: EventRecord.checkin
        case .transfer: EventRecord.transfer
        case .maintenance: EventRecord.maintenance
        case .lost, .found: EventRecord.stateChange
        case .created: EventRecord.created
        case .updated: EventRecord.updated
        case .locationRecorded: EventRecord.locationRecorded
        }
    }
}

enum ToolArchiveReason: String, CaseIterable, Identifiable {
    case lost, damaged, other
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .lost: "Lost"
        case .damaged: "Damaged"
        case .other: "Other"
        }
    }
}

enum TaskAction: String, Codable, CaseIterable {
    case created, statusChanged, assigned, comment, photo
    case completed, hoursLogged, updated

    var displayName: String {
        switch self {
        case .created: "Created"
        case .statusChanged: "Status Changed"
        case .assigned: "Assigned"
        case .comment: "Comment"
        case .photo: "Photo Added"
        case .completed: "Completed"
        case .hoursLogged: "Hours Logged"
        case .updated: "Updated"
        }
    }

    var icon: String {
        switch self {
        case .created: "plus.circle.fill"
        case .statusChanged: "arrow.triangle.2.circlepath"
        case .assigned: "person.badge.plus"
        case .comment: "text.bubble.fill"
        case .photo: "camera.fill"
        case .completed: "checkmark.circle.fill"
        case .hoursLogged: "timer"
        case .updated: "pencil.circle.fill"
        }
    }

    var colorName: String {
        switch self {
        case .created: "blue"
        case .statusChanged: "orange"
        case .assigned: "purple"
        case .comment: "gray"
        case .photo: "teal"
        case .completed: "green"
        case .hoursLogged: "indigo"
        case .updated: "gray"
        }
    }

    var eventType: String {
        switch self {
        case .created: EventRecord.created
        case .statusChanged: EventRecord.statusChange
        case .assigned: EventRecord.assignment
        case .comment: EventRecord.comment
        case .photo: EventRecord.photoAdded
        case .completed: EventRecord.completion
        case .hoursLogged: EventRecord.hoursLogged
        case .updated: EventRecord.updated
        }
    }

    static func fromEventType(_ type: String) -> TaskAction {
        switch type {
        case EventRecord.created: .created
        case EventRecord.statusChange: .statusChanged
        case EventRecord.assignment: .assigned
        case EventRecord.comment: .comment
        case EventRecord.photoAdded: .photo
        case EventRecord.completion: .completed
        case EventRecord.hoursLogged: .hoursLogged
        default: .updated
        }
    }
}

enum SupplyAction: String, Codable, CaseIterable {
    case created, restock, consume, updated, deleted, adjust

    var displayName: String {
        switch self {
        case .created: "Created"
        case .restock: "Restocked"
        case .consume: "Consumed"
        case .updated: "Updated"
        case .deleted: "Deleted"
        case .adjust: "Adjusted"
        }
    }

    var icon: String {
        switch self {
        case .created: "plus.circle.fill"
        case .restock: "arrow.up.circle.fill"
        case .consume: "arrow.down.circle.fill"
        case .updated: "pencil.circle.fill"
        case .deleted: "trash.circle.fill"
        case .adjust: "slider.horizontal.3"
        }
    }

    var colorName: String {
        switch self {
        case .created: "blue"
        case .restock: "green"
        case .consume: "orange"
        case .updated: "gray"
        case .deleted: "red"
        case .adjust: "indigo"
        }
    }

    var eventType: String { "supply_\(rawValue)" }

    static func fromEventType(_ type: String) -> SupplyAction {
        SupplyAction(rawValue: type.replacingOccurrences(of: "supply_", with: "")) ?? .updated
    }
}
