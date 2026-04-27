import Foundation

// ============================================================================
// TAXONOMY — Object / relationship / event / location type enums
// plus static shortcuts on records for stringly-typed DB columns.
// ============================================================================

enum V2ObjectType: String, CaseIterable, Codable, Sendable {
    // Inventory
    case tool, supply, bundle, category, team
    case position
    case inspectionTemplate = "inspection_template"

    // Projects & work
    /// Freeform scratchpad / clipboard backed by `ObjectRecord` and `meta.lines`.
    case note
    case project
    /// One roster for a project calendar day — foreman schedules workers; edges `scheduled_on` attach people.
    case workShift = "work_shift"
    case task
    case taskCategory = "task_category"
    case taskTemplate = "task_template"
    /// Logical phase for a project (drawings filtered by `meta.phase_id` on blueprint objects).
    case projectPhase = "project_phase"

    // Space
    case site
    case drawing

    // Attachments
    case attachment
    case checklistItem = "checklist_item"

    // People
    case contact
}

enum V2ObjectStatus: String, CaseIterable, Codable, Sendable {
    case active, archived
    case upcoming, completed, onHold = "on_hold", cancelled
    /// Assignee/collaborator marked done; creator must confirm before counts as completed.
    case pendingCompletionReview = "pending_completion_review"
}

enum V2RelationshipType: String, CaseIterable, Codable, Sendable {
    case assignedTo = "assigned_to"
    case assignedToProject = "assigned_to_project"
    case belongsToProject = "belongs_to_project"
    case containedIn = "contained_in"
    case memberOf = "member_of"
    case grantedAccess = "granted_access"
    case templateFor = "template_for"
    /// Subject = subordinate user id, target = manager user id (within `org_id`).
    case reportsTo = "reports_to"

    case childOf = "child_of"
    case assignedToTeam = "assigned_to_team"
    case belongsToCategory = "belongs_to_category"
    case attachedTo = "attached_to"
    /// Tool or supply object is planned / reserved for a task. Does **not** assert physical location; use `api.location` for last recorded placement.
    case allocatedToTask = "allocated_to_task"
    /// Person (`subject_id` = user UUID) is on a `work_shift` roster (`target_id`).
    case scheduledOn = "scheduled_on"
}

enum V2EventType: String, CaseIterable, Codable, Sendable {
    // Inventory
    case checkout, checkin, transfer, maintenance
    case stateChange = "state_change"
    case created, updated
    case locationRecorded = "location_recorded"
    case consumed, restocked
    case swapRequest = "swap_request"
    case inspection
    case accessRequest = "access_request"
    /// Person-to-person profile connection (`UserConnectionService` → `api.event`).
    case connectionRequest = "connection_request"

    // Tasks
    case statusChange = "status_change"
    case comment
    case assignment
    case completion
    case hoursLogged = "hours_logged"
    case photoAdded = "photo_added"

    // Project shift / session events (`work_shift`, roster, optional `work_session_*` timeline data)
    case schedulePublished = "schedule_published"
    case scheduleConfirmed = "schedule_confirmed"
    case scheduleDeclined = "schedule_declined"
    /// Clock-in: `object_id` = project, `actor_id` = worker, payload `session_id` + location fields.
    case workSessionStart = "work_session_start"
    case workSessionEnd = "work_session_end"
    /// Foreman safety review on a `work_shift`: payload `subject_user_id`, `flagged` (bool), optional `note`.
    case presenceReviewed = "presence_reviewed"
}

enum V2LocationSource: String, CaseIterable, Codable, Sendable {
    case manual, gps, qr, geofence, site
    /// Future / intended placement — does not assert physical presence; excluded from `currentLocation` (physical pin).
    case planned
}

// MARK: - Inventory events (meaningful state transitions only)

enum InventoryEvent: String, CaseIterable, Codable, Sendable {
    case taken, returned, transferred
    case assigned, unassigned
    case inspected, damaged, lost, found
    case consumed, restocked
    case moved

    var displayName: String {
        switch self {
        case .taken:       "Taken"
        case .returned:    "Returned"
        case .transferred: "Transferred"
        case .assigned:    "Assigned"
        case .unassigned:  "Unassigned"
        case .inspected:   "Inspected"
        case .damaged:     "Damaged"
        case .lost:        "Lost"
        case .found:       "Found"
        case .consumed:    "Consumed"
        case .restocked:   "Restocked"
        case .moved:       "Moved"
        }
    }

    var icon: String {
        switch self {
        case .taken:       "arrow.up.right.circle.fill"
        case .returned:    "arrow.down.left.circle.fill"
        case .transferred: "arrow.left.arrow.right.circle.fill"
        case .assigned:    "person.badge.plus"
        case .unassigned:  "person.badge.minus"
        case .inspected:   "checkmark.shield.fill"
        case .damaged:     "wrench.and.screwdriver"
        case .lost:        "exclamationmark.triangle.fill"
        case .found:       "checkmark.circle.fill"
        case .consumed:    "arrow.down.circle.fill"
        case .restocked:   "arrow.up.circle.fill"
        case .moved:       "mappin.and.ellipse"
        }
    }

    var colorName: String {
        switch self {
        case .taken:       "orange"
        case .returned:    "green"
        case .transferred: "blue"
        case .assigned:    "purple"
        case .unassigned:  "gray"
        case .inspected:   "teal"
        case .damaged:     "red"
        case .lost:        "red"
        case .found:       "green"
        case .consumed:    "orange"
        case .restocked:   "green"
        case .moved:       "blue"
        }
    }

    static let toolEvents: [InventoryEvent] = [.taken, .returned, .transferred, .assigned, .unassigned, .inspected, .damaged, .lost, .found, .moved]
    static let supplyEvents: [InventoryEvent] = [.consumed, .restocked, .transferred, .assigned, .unassigned, .moved]

    static func fromLegacy(_ type: String) -> InventoryEvent? {
        switch type {
        case "checkout":        .taken
        case "checkin":         .returned
        case "transfer":        .transferred
        case "maintenance":     .damaged
        case "inspection":      .inspected
        case "assignment":      .assigned
        case "consumed", "supply_consume": .consumed
        case "restocked", "supply_restock": .restocked
        case "state_change":    nil
        case "check_out":       .taken
        case "check_in":        .returned
        default:                nil
        }
    }
}

// MARK: - Object taxonomy shortcuts

extension ObjectRecord {
    static let typeTool = V2ObjectType.tool.rawValue
    static let typeSupply = V2ObjectType.supply.rawValue
    static let typeBundle = V2ObjectType.bundle.rawValue
    static let typeCategory = V2ObjectType.category.rawValue
    static let typeTeam = V2ObjectType.team.rawValue
    static let typePosition = V2ObjectType.position.rawValue
    static let typeInspectionTemplate = V2ObjectType.inspectionTemplate.rawValue
    static let typeProject = V2ObjectType.project.rawValue
    static let typeWorkShift = V2ObjectType.workShift.rawValue
    static let typeNote = V2ObjectType.note.rawValue
    static let typeTask = V2ObjectType.task.rawValue
    static let typeTaskCategory = V2ObjectType.taskCategory.rawValue
    static let typeTaskTemplate = V2ObjectType.taskTemplate.rawValue
    static let typeProjectPhase = V2ObjectType.projectPhase.rawValue
    static let typeSite = V2ObjectType.site.rawValue
    static let typeDrawing = V2ObjectType.drawing.rawValue
    static let typeAttachment = V2ObjectType.attachment.rawValue
    static let typeChecklistItem = V2ObjectType.checklistItem.rawValue
    static let typeContact = V2ObjectType.contact.rawValue

    var isTool: Bool { type == Self.typeTool }
    var isSupply: Bool { type == Self.typeSupply }
    var isBundle: Bool { type == Self.typeBundle }
    var isCategory: Bool { type == Self.typeCategory }
    var isTeam: Bool { type == Self.typeTeam }
    var isProject: Bool { type == Self.typeProject }
    var isWorkShift: Bool { type == Self.typeWorkShift }
    var isNote: Bool { type == Self.typeNote }
    var isTask: Bool { type == Self.typeTask }
    var isProjectPhase: Bool { type == Self.typeProjectPhase }
    var isSite: Bool { type == Self.typeSite }
    var isDrawing: Bool { type == Self.typeDrawing }
    var isChecklistItem: Bool { type == Self.typeChecklistItem }
    var isContact: Bool { type == Self.typeContact }
    var isPersonal: Bool { org?.slug?.hasPrefix("personal-") == true }

    var objectType: V2ObjectType? { V2ObjectType(rawValue: type) }
}

// MARK: - Relationship taxonomy shortcuts

extension RelationshipRecord {
    static let assignedTo = V2RelationshipType.assignedTo.rawValue
    static let assignedToProject = V2RelationshipType.assignedToProject.rawValue
    static let belongsToProject = V2RelationshipType.belongsToProject.rawValue
    static let containedIn = V2RelationshipType.containedIn.rawValue
    static let memberOf = V2RelationshipType.memberOf.rawValue
    static let grantedAccess = V2RelationshipType.grantedAccess.rawValue
    static let templateFor = V2RelationshipType.templateFor.rawValue
    static let reportsTo = V2RelationshipType.reportsTo.rawValue
    static let childOf = V2RelationshipType.childOf.rawValue
    static let assignedToTeam = V2RelationshipType.assignedToTeam.rawValue
    static let belongsToCategory = V2RelationshipType.belongsToCategory.rawValue
    static let attachedTo = V2RelationshipType.attachedTo.rawValue
    static let allocatedToTask = V2RelationshipType.allocatedToTask.rawValue
    static let scheduledOn = V2RelationshipType.scheduledOn.rawValue

    var collaboratorCanEdit: Bool {
        get { meta.bool("can_edit") ?? false }
        set { meta["can_edit"] = .bool(newValue) }
    }
    var collaboratorCanComplete: Bool {
        get { meta.bool("can_complete") ?? true }
        set { meta["can_complete"] = .bool(newValue) }
    }
    var collaboratorCanLeave: Bool {
        get { meta.bool("can_leave") ?? true }
        set { meta["can_leave"] = .bool(newValue) }
    }
    var collaboratorCanInvite: Bool {
        get { meta.bool("can_invite") ?? false }
        set { meta["can_invite"] = .bool(newValue) }
    }

    // -- `scheduled_on` (user → `work_shift`) — confirm / decline on roster line --

    var scheduledConfirmedAt: Date? {
        get { meta.date("scheduled_confirmed_at") }
        set { meta["scheduled_confirmed_at"] = .from(newValue) }
    }
    var scheduledDeclinedAt: Date? {
        get { meta.date("scheduled_declined_at") }
        set { meta["scheduled_declined_at"] = .from(newValue) }
    }
    var scheduledDeclineReason: String? {
        get { meta.string("scheduled_decline_reason") }
        set { meta["scheduled_decline_reason"] = .from(newValue) }
    }
}

// MARK: - Event taxonomy shortcuts

extension EventRecord {
    static let checkout = V2EventType.checkout.rawValue
    static let checkin = V2EventType.checkin.rawValue
    static let transfer = V2EventType.transfer.rawValue
    static let maintenance = V2EventType.maintenance.rawValue
    static let stateChange = V2EventType.stateChange.rawValue
    static let created = V2EventType.created.rawValue
    static let updated = V2EventType.updated.rawValue
    static let consumed = V2EventType.consumed.rawValue
    static let restocked = V2EventType.restocked.rawValue
    static let swapRequest = V2EventType.swapRequest.rawValue
    static let inspection = V2EventType.inspection.rawValue
    static let accessRequest = V2EventType.accessRequest.rawValue
    static let connectionRequest = V2EventType.connectionRequest.rawValue
    static let statusChange = V2EventType.statusChange.rawValue
    static let comment = V2EventType.comment.rawValue
    static let assignment = V2EventType.assignment.rawValue
    static let completion = V2EventType.completion.rawValue
    static let hoursLogged = V2EventType.hoursLogged.rawValue
    static let photoAdded = V2EventType.photoAdded.rawValue
    static let locationRecorded = V2EventType.locationRecorded.rawValue
    static let schedulePublished = V2EventType.schedulePublished.rawValue
    static let scheduleConfirmed = V2EventType.scheduleConfirmed.rawValue
    static let scheduleDeclined = V2EventType.scheduleDeclined.rawValue
    static let workSessionStart = V2EventType.workSessionStart.rawValue
    static let workSessionEnd = V2EventType.workSessionEnd.rawValue
    static let presenceReviewed = V2EventType.presenceReviewed.rawValue
}
