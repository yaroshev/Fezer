import Foundation

// MARK: - Task Category Model
struct TaskCategory: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    var color: String
    var icon: String
    var isActive: Bool
    let createdAt: Date
    var updatedAt: Date?
    
    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        color: String = "blue",
        icon: String = "list.bullet",
        isActive: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.color = color
        self.icon = icon
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    // Construction-specific category types
    static let constructionCategories: [TaskCategory] = [
        TaskCategory(name: "Site Preparation", description: "Site clearing, excavation, and preparation work", color: "brown", icon: "hammer.fill"),
        TaskCategory(name: "Foundation", description: "Foundation work including forming and pouring", color: "gray", icon: "building.2.fill"),
        TaskCategory(name: "Framing", description: "Structural framing and formwork", color: "yellow", icon: "square.stack.3d.up.fill"),
        TaskCategory(name: "Quality Control", description: "Inspections and quality checks", color: "green", icon: "checkmark.seal.fill"),
        TaskCategory(name: "Material Management", description: "Material ordering, delivery, and inventory", color: "orange", icon: "shippingbox.fill"),
        TaskCategory(name: "Safety", description: "Safety inspections and compliance", color: "red", icon: "shield.fill"),
        TaskCategory(name: "Cleanup", description: "Site cleanup and waste management", color: "purple", icon: "trash.fill"),
        TaskCategory(name: "Documentation", description: "Photo documentation and reporting", color: "blue", icon: "camera.fill"),
        TaskCategory(name: "Client Communication", description: "Client updates and coordination", color: "teal", icon: "person.2.fill"),
        TaskCategory(name: "General", description: "General tasks and miscellaneous work", color: "indigo", icon: "list.bullet")
    ]
}

// MARK: - Fezer Task Model (renamed to avoid conflicts with MyProjects feature)
struct FezerTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var description: String?
    var categoryId: UUID?
    var projectId: UUID?
    var parentTaskId: UUID?
    var companyId: UUID?
    var locationId: UUID?
    var priority: FezerTaskPriority
    var status: FezerTaskStatus
    var assignedTo: UUID?
    var assignedTeams: [UUID]
    let createdBy: UUID
    var startDate: Date?
    var dueDate: Date?
    var completedAt: Date?
    var estimatedHours: Double?
    var actualHours: Double?
    var progress: Double?
    var location: String?
    var safetyRequirements: String?
    var materialsNeeded: String?
    var dependencies: String?
    var instructions: String?
    var templateId: UUID?
    let createdAt: Date
    var updatedAt: Date?
    var isActive: Bool
    
    var isParentTask: Bool { parentTaskId == nil }
    var isPersonal: Bool { companyId == nil }
    
    // Assignee permissions (set by task creator)
    var assigneeCanEdit: Bool
    var assigneeCanComplete: Bool
    var assigneeCanLeave: Bool
    
    // Additional computed properties
    var isOverdue: Bool {
        guard let dueDate = dueDate else { return false }
        return Date() > dueDate && status != .completed
    }
    
    var formattedDueDate: String? {
        guard let dueDate = dueDate else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: dueDate)
    }
    
    var statusColor: String {
        status.color
    }
    
    var priorityColor: String {
        priority.color
    }
    
    var hasTeamAssignment: Bool {
        !assignedTeams.isEmpty
    }
    
    var hasIndividualAssignment: Bool {
        assignedTo != nil
    }
    
    var isAssigned: Bool {
        hasIndividualAssignment || hasTeamAssignment
    }
    
    init(
        id: UUID = UUID(),
        title: String,
        description: String? = nil,
        categoryId: UUID? = nil,
        projectId: UUID? = nil,
        parentTaskId: UUID? = nil,
        companyId: UUID? = nil,
        locationId: UUID? = nil,
        priority: FezerTaskPriority = .medium,
        status: FezerTaskStatus = .upcoming,
        assignedTo: UUID? = nil,
        assignedTeams: [UUID] = [],
        createdBy: UUID,
        startDate: Date? = nil,
        dueDate: Date? = nil,
        completedAt: Date? = nil,
        estimatedHours: Double? = nil,
        actualHours: Double? = nil,
        progress: Double? = nil,
        location: String? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        dependencies: String? = nil,
        instructions: String? = nil,
        templateId: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil,
        isActive: Bool = true,
        assigneeCanEdit: Bool = false,
        assigneeCanComplete: Bool = true,
        assigneeCanLeave: Bool = false
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.categoryId = categoryId
        self.projectId = projectId
        self.parentTaskId = parentTaskId
        self.companyId = companyId
        self.locationId = locationId
        self.priority = priority
        self.status = status
        self.assignedTo = assignedTo
        self.assignedTeams = assignedTeams
        self.createdBy = createdBy
        self.startDate = startDate
        self.dueDate = dueDate
        self.completedAt = completedAt
        self.estimatedHours = estimatedHours
        self.actualHours = actualHours
        self.progress = progress
        self.location = location
        self.safetyRequirements = safetyRequirements
        self.materialsNeeded = materialsNeeded
        self.dependencies = dependencies
        self.instructions = instructions
        self.templateId = templateId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isActive = isActive
        self.assigneeCanEdit = assigneeCanEdit
        self.assigneeCanComplete = assigneeCanComplete
        self.assigneeCanLeave = assigneeCanLeave
    }
}

// MARK: - Fezer Task Priority Enum
enum FezerTaskPriority: String, Codable, CaseIterable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    case urgent = "urgent"
    case extreme = "extreme"
    
    var displayName: String {
        switch self {
        case .low:
            return "Low"
        case .medium:
            return "Medium"  
        case .high:
            return "High"
        case .urgent:
            return "Urgent"
        case .extreme:
            return "Extreme"
        }
    }
    
    var color: String {
        switch self {
        case .low:
            return "green"
        case .medium:
            return "blue"
        case .high:
            return "orange"
        case .urgent:
            return "red"
        case .extreme:
            return "red"
        }
    }
    
    var sortOrder: Int {
        switch self {
        case .extreme: return 5
        case .urgent: return 4
        case .high: return 3
        case .medium: return 2
        case .low: return 1
        }
    }
}

// MARK: - Fezer Task Status Enum
enum FezerTaskStatus: String, Codable, CaseIterable {
    case upcoming = "upcoming"
    case active = "active"
    case completed = "completed"
    case onHold = "on_hold"
    case cancelled = "cancelled"
    
    var displayName: String {
        switch self {
        case .upcoming:
            return "Upcoming"
        case .active:
            return "Active"
        case .completed:
            return "Completed"
        case .onHold:
            return "On Hold"
        case .cancelled:
            return "Cancelled"
        }
    }
    
    var color: String {
        switch self {
        case .upcoming:
            return "orange"
        case .active:
            return "blue"
        case .completed:
            return "green"
        case .onHold:
            return "yellow"
        case .cancelled:
            return "red"
        }
    }
    
    var sortOrder: Int {
        switch self {
        case .active: return 4
        case .upcoming: return 3
        case .onHold: return 2
        case .completed: return 1
        case .cancelled: return 0
        }
    }
    
    var icon: String {
        switch self {
        case .upcoming:
            return "clock.fill"
        case .active:
            return "play.circle.fill"
        case .completed:
            return "checkmark.circle.fill"
        case .onHold:
            return "pause.circle.fill"
        case .cancelled:
            return "xmark.circle.fill"
        }
    }
    
    // Backward compatibility mapping
    static func fromLegacyStatus(_ legacyStatus: String) -> FezerTaskStatus {
        switch legacyStatus {
        case "not_started":
            return .upcoming
        case "in_progress":
            return .active
        default:
            return FezerTaskStatus(rawValue: legacyStatus) ?? .upcoming
        }
    }
    
    // For database compatibility
    var legacyValue: String {
        switch self {
        case .upcoming:
            return "not_started"
        case .active:
            return "in_progress"
        default:
            return self.rawValue
        }
    }
}

// MARK: - Fezer Task Update Model
struct FezerTaskUpdate: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let updatedBy: UUID
    var updateType: FezerTaskUpdateType
    var content: String?
    var oldValue: String?
    var newValue: String?
    var photoUrl: String?
    var hoursLogged: Double?
    let createdAt: Date
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        updatedBy: UUID,
        updateType: FezerTaskUpdateType,
        content: String? = nil,
        oldValue: String? = nil,
        newValue: String? = nil,
        photoUrl: String? = nil,
        hoursLogged: Double? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.updatedBy = updatedBy
        self.updateType = updateType
        self.content = content
        self.oldValue = oldValue
        self.newValue = newValue
        self.photoUrl = photoUrl
        self.hoursLogged = hoursLogged
        self.createdAt = createdAt
    }
}

// MARK: - Fezer Task Update Type Enum
enum FezerTaskUpdateType: String, Codable, CaseIterable {
    case comment = "comment"
    case statusChange = "status_change"
    case assignment = "assignment"
    case progress = "progress"
    case photo = "photo"
    case completion = "completion"
    case issue = "issue"
    case workSession = "work_session"
    
    var displayName: String {
        switch self {
        case .comment:
            return "Comment"
        case .statusChange:
            return "Status Changed"
        case .assignment:
            return "Assignment"
        case .progress:
            return "Progress Update"
        case .photo:
            return "Photo Added"
        case .completion:
            return "Completed"
        case .issue:
            return "Issue"
        case .workSession:
            return "Work Session"
        }
    }
    
    var icon: String {
        switch self {
        case .comment:
            return "text.bubble"
        case .statusChange:
            return "arrow.triangle.2.circlepath"
        case .assignment:
            return "person.badge.plus"
        case .progress:
            return "chart.line.uptrend.xyaxis"
        case .photo:
            return "camera"
        case .completion:
            return "checkmark.circle"
        case .issue:
            return "exclamationmark.circle"
        case .workSession:
            return "timer"
        }
    }
}

// MARK: - Task Attachment Model
struct TaskAttachment: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    var fileName: String
    var filePath: String
    var fileType: String
    var fileSize: Int64
    let uploadedBy: UUID
    var description: String?
    let createdAt: Date
    
    var displayFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSize)
    }
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        fileName: String,
        filePath: String,
        fileType: String,
        fileSize: Int64,
        uploadedBy: UUID,
        description: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.fileName = fileName
        self.filePath = filePath
        self.fileType = fileType
        self.fileSize = fileSize
        self.uploadedBy = uploadedBy
        self.description = description
        self.createdAt = createdAt
    }
}

// MARK: - Task Checklist Item Model
struct TaskChecklistItem: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    var itemText: String
    var isCompleted: Bool
    var completedBy: UUID?
    var completedAt: Date?
    var assignedTo: UUID?
    var sortOrder: Int
    var comment: String?
    let createdAt: Date
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        itemText: String,
        isCompleted: Bool = false,
        completedBy: UUID? = nil,
        completedAt: Date? = nil,
        assignedTo: UUID? = nil,
        sortOrder: Int = 0,
        comment: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.itemText = itemText
        self.isCompleted = isCompleted
        self.completedBy = completedBy
        self.completedAt = completedAt
        self.assignedTo = assignedTo
        self.sortOrder = sortOrder
        self.comment = comment
        self.createdAt = createdAt
    }
}

// MARK: - Task Checklist Item Attachment Model
struct TaskChecklistItemAttachment: Identifiable, Codable, Hashable {
    let id: UUID
    let checklistItemId: UUID
    var fileName: String
    var filePath: String
    var fileType: String
    var fileSize: Int64
    let uploadedBy: UUID?
    let createdAt: Date
    
    var displayFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSize)
    }
    
    init(
        id: UUID = UUID(),
        checklistItemId: UUID,
        fileName: String,
        filePath: String,
        fileType: String,
        fileSize: Int64,
        uploadedBy: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.checklistItemId = checklistItemId
        self.fileName = fileName
        self.filePath = filePath
        self.fileType = fileType
        self.fileSize = fileSize
        self.uploadedBy = uploadedBy
        self.createdAt = createdAt
    }
}

// MARK: - Task Detailed View Model (for joining with related data)
struct TaskDetailed: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var description: String?
    var categoryId: UUID?
    var projectId: UUID?
    var parentTaskId: UUID?
    var companyId: UUID?
    var locationId: UUID?
    var priority: FezerTaskPriority
    var status: FezerTaskStatus
    var assignedTo: UUID?
    let createdBy: UUID
    var startDate: Date?
    var dueDate: Date?
    var completedAt: Date?
    var estimatedHours: Double?
    var actualHours: Double?
    var progress: Double?
    var location: String?
    var safetyRequirements: String?
    var materialsNeeded: String?
    var dependencies: String?
    let createdAt: Date
    var updatedAt: Date?
    var isActive: Bool
    
    // Related data
    var categoryName: String?
    var categoryColor: String?
    var categoryIcon: String?
    var projectName: String?
    var projectLocation: String?
    var assignedFullName: String?
    var creatorFullName: String?
    var companyName: String?
    var locationName: String?
    var locationCode: String?
    var locationTypeName: String?
    var locationPath: String?
    
    var isPersonal: Bool { companyId == nil }
    
    // Assignee permissions (set by task creator)
    var assigneeCanEdit: Bool = false
    var assigneeCanComplete: Bool = true
    var assigneeCanLeave: Bool = false
    
    var assignedUserDisplayName: String? {
        return assignedFullName
    }
    
    var creatorDisplayName: String {
        return creatorFullName ?? "Unknown User"
    }
    
    // Additional computed properties
    var isOverdue: Bool {
        guard let dueDate = dueDate else { return false }
        return Date() > dueDate && status != .completed
    }
    
    var formattedDueDate: String? {
        guard let dueDate = dueDate else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: dueDate)
    }
    
    var statusColor: String {
        status.color
    }
    
    var priorityColor: String {
        priority.color
    }

    /// Matches the default single-tap “+” quick task; sorted first within its priority bucket until the user changes title, notes, dates, category, project, assignee, or priority.
    var isDefaultDraftTask: Bool {
        let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard desc.isEmpty else { return false }
        return title.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("New Task") == .orderedSame
            && dueDate == nil && startDate == nil
            && categoryId == nil && projectId == nil
            && parentTaskId == nil
            && assignedTo == nil
            && priority == .medium
    }
}

// MARK: - Task Statistics Model
struct TaskStatistics: Codable {
    let projectId: UUID?
    let totalTasks: Int
    let completedTasks: Int
    let activeTasks: Int
    let upcomingTasks: Int
    let overdueTasks: Int
    let urgentTasks: Int
    
    var completionPercentage: Double {
        guard totalTasks > 0 else { return 0 }
        return Double(completedTasks) / Double(totalTasks) * 100
    }
    
    var progressPercentage: Double {
        guard totalTasks > 0 else { return 0 }
        return Double(completedTasks + activeTasks) / Double(totalTasks) * 100
    }
}

// MARK: - Database Response Models

// Task Category Response
struct TaskCategoryResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let color: String
    let icon: String
    let is_active: Bool
    let created_at: String
    let updated_at: String?
}

// Task Response - Updated with new fields
struct TaskResponse: Codable {
    let id: String
    let title: String
    let description: String?
    let category_id: String?
    let project_id: String?
    let parent_task_id: String?
    let company_id: String?
    let location_id: String?
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let start_date: String?
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let progress: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let instructions: String?
    let template_id: String?
    let created_at: String
    let updated_at: String?
    let is_active: Bool
    let assignee_can_edit: Bool?
    let assignee_can_complete: Bool?
    let assignee_can_leave: Bool?
}

// Task Detailed Response - Updated with new fields
struct TaskDetailedResponse: Codable {
    let id: String
    let title: String
    let description: String?
    let category_id: String?
    let project_id: String?
    let company_id: String?
    let location_id: String?
    let parent_task_id: String?
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let start_date: String?
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let progress: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let instructions: String?
    let template_id: String?
    let created_at: String
    let updated_at: String?
    let is_active: Bool
    let category_name: String?
    let category_color: String?
    let category_icon: String?
    let project_name: String?
    let project_location: String?
    let assigned_full_name: String?
    let creator_full_name: String?
    let company_name: String?
    let location_name: String?
    let location_code: String?
    let location_type_name: String?
    let location_path: String?
    let assigned_teams: [TaskTeamResponse]?
    let assignee_can_edit: Bool?
    let assignee_can_complete: Bool?
    let assignee_can_leave: Bool?
}

// Task Team Assignment Response
struct TaskTeamResponse: Codable {
    let id: String
    let task_id: String
    let team_id: String
    let assigned_at: String
    let assigned_by: String
    let team_name: String?
}

// Task Drawing Response
struct TaskDrawingResponse: Codable {
    let id: String
    let task_id: String
    let title: String
    let description: String?
    let file_path: String
    let file_name: String
    let file_size: Int64
    let file_type: String
    let drawing_type: String
    let uploaded_by: String
    let created_at: String
    let updated_at: String?
}

// Task Template Response
struct TaskTemplateResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let category_id: String?
    let default_priority: String
    let estimated_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let instructions: String?
    let created_by: String
    let created_at: String
    let updated_at: String?
    let is_active: Bool
}

// Task Checklist Template Response
struct TaskChecklistTemplateResponse: Codable {
    let id: String
    let template_id: String
    let item_text: String
    let is_required: Bool
    let sort_order: Int
}

// Fezer Task Update Response
struct FezerTaskUpdateResponse: Codable {
    let id: String
    let task_id: String
    let updated_by: String
    let update_type: String
    let content: String?
    let old_value: String?
    let new_value: String?
    let photo_url: String?
    let hours_logged: Double?
    let created_at: String
}

// Fezer Task Attachment Response
struct FezerTaskAttachmentResponse: Codable {
    let id: String
    let task_id: String
    let file_name: String
    let file_path: String
    let file_type: String
    let file_size: Int64
    let uploaded_by: String
    let description: String?
    let created_at: String
}

// Fezer Task Checklist Item Response
struct FezerTaskChecklistItemResponse: Codable {
    let id: String
    let task_id: String
    let item_text: String
    let is_completed: Bool
    let completed_by: String?
    let completed_at: String?
    let owner_id: String?
    let sort_order: Int
    let comment: String?
    let created_at: String
}

// Fezer Task Checklist Item Attachment Response
struct FezerTaskChecklistItemAttachmentResponse: Codable {
    let id: String
    let checklist_item_id: String
    let file_name: String
    let file_path: String
    let file_type: String
    let file_size: Int64
    let uploaded_by: String?
    let created_at: String
}

// Task Statistics Response
struct TaskStatisticsResponse: Codable {
    let project_id: String?
    let total_tasks: Int
    let completed_tasks: Int
    let active_tasks: Int
    let upcoming_tasks: Int
    let overdue_tasks: Int
    let urgent_tasks: Int
}

// MARK: - Task Sharing Models

// Invite status for task sharing
enum TaskInviteStatus: String, Codable, CaseIterable, Hashable {
    case pending = "pending"
    case accepted = "accepted"
    case declined = "declined"
    case expired = "expired"
}

// Represents an invite to collaborate on a task
struct TaskShareInvite: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let inviterId: UUID
    var inviteeEmail: String?
    var inviteeUserId: UUID?
    let token: String
    var status: TaskInviteStatus
    let createdAt: Date
    var expiresAt: Date?
}

// Represents a user who has accepted an invite and can view the task
struct TaskCollaborator: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let userId: UUID
    let createdAt: Date
    /// Granular permissions for this collaborator row (api.task_collaborators).
    let canEdit: Bool
    let canComplete: Bool
    let canLeave: Bool
}

// MARK: - Database Response Models (Sharing)

struct TaskShareInviteResponse: Codable {
    let id: String
    let task_id: String
    let inviter_id: String
    let invitee_email: String?
    let invitee_user_id: String?
    let token: String
    let status: String
    let created_at: String
    let expires_at: String?
}

struct TaskCollaboratorResponse: Codable {
    let id: String
    let task_id: String
    let user_id: String
    let created_at: String
    let can_edit: Bool?
    let can_complete: Bool?
    let can_leave: Bool?
}

// MARK: - Insert Payloads (Sharing)

struct TaskShareInviteInsert: Codable {
    let id: String
    let task_id: String
    let inviter_id: String
    let invitee_email: String?
    let invitee_user_id: String?
    let token: String
    let status: String
    let created_at: String
    let expires_at: String?
}

struct TaskCollaboratorInsert: Encodable {
    let id: String
    let task_id: String
    let user_id: String
    let created_at: String
    let can_edit: Bool?
    let can_complete: Bool?
    let can_leave: Bool?

    enum CodingKeys: String, CodingKey {
        case id, task_id, user_id, created_at, can_edit, can_complete, can_leave
    }

    init(
        id: String,
        task_id: String,
        user_id: String,
        created_at: String,
        can_edit: Bool? = nil,
        can_complete: Bool? = nil,
        can_leave: Bool? = nil
    ) {
        self.id = id
        self.task_id = task_id
        self.user_id = user_id
        self.created_at = created_at
        self.can_edit = can_edit
        self.can_complete = can_complete
        self.can_leave = can_leave
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(task_id, forKey: .task_id)
        try c.encode(user_id, forKey: .user_id)
        try c.encode(created_at, forKey: .created_at)
        try c.encodeIfPresent(can_edit, forKey: .can_edit)
        try c.encodeIfPresent(can_complete, forKey: .can_complete)
        try c.encodeIfPresent(can_leave, forKey: .can_leave)
    }
}

// MARK: - Converters (Sharing)

extension TaskShareInvite {
    static func fromResponse(_ r: TaskShareInviteResponse) -> TaskShareInvite? {
        guard let id = UUID(uuidString: r.id),
              let taskId = UUID(uuidString: r.task_id),
              let inviter = UUID(uuidString: r.inviter_id),
              let status = TaskInviteStatus(rawValue: r.status),
              let createdAt = ISO8601DateFormatter().date(from: r.created_at) else {
            return nil
        }
        let inviteeUser = r.invitee_user_id.flatMap { UUID(uuidString: $0) }
        let expires = r.expires_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        return TaskShareInvite(
            id: id,
            taskId: taskId,
            inviterId: inviter,
            inviteeEmail: r.invitee_email,
            inviteeUserId: inviteeUser,
            token: r.token,
            status: status,
            createdAt: createdAt,
            expiresAt: expires
        )
    }
}

extension TaskCollaborator {
    static func fromResponse(_ r: TaskCollaboratorResponse) -> TaskCollaborator? {
        guard let id = UUID(uuidString: r.id),
              let taskId = UUID(uuidString: r.task_id),
              let userId = UUID(uuidString: r.user_id),
              let createdAt = ISO8601DateFormatter().date(from: r.created_at) else {
            return nil
        }
        // Defaults match migration / manage sheet baselines for pre-migration or sparse API rows
        let canEdit = r.can_edit ?? false
        let canComplete = r.can_complete ?? true
        let canLeave = r.can_leave ?? true
        return TaskCollaborator(
            id: id,
            taskId: taskId,
            userId: userId,
            createdAt: createdAt,
            canEdit: canEdit,
            canComplete: canComplete,
            canLeave: canLeave
        )
    }
}

// MARK: - Database Insert Models

struct TaskCategoryInsert: Codable {
    let id: String
    let name: String
    let description: String?
    let color: String
    let icon: String
    let is_active: Bool
    let created_at: String
    
    init(from category: TaskCategory) {
        self.id = category.id.uuidString
        self.name = category.name
        self.description = category.description
        self.color = category.color
        self.icon = category.icon
        self.is_active = category.isActive
        self.created_at = ISO8601DateFormatter().string(from: category.createdAt)
    }
}

struct TaskInsert: Codable {
    let id: String
    let title: String
    let description: String?
    let category_id: String?
    let project_id: String?
    let parent_task_id: String?
    let company_id: String?
    let location_id: String?
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let start_date: String?
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let progress: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let instructions: String?
    let template_id: String?
    let created_at: String
    let is_active: Bool
    let assignee_can_edit: Bool
    let assignee_can_complete: Bool
    let assignee_can_leave: Bool
    
    init(from task: FezerTask) {
        self.id = task.id.uuidString
        self.title = task.title
        self.description = task.description
        self.category_id = task.categoryId?.uuidString
        self.project_id = task.projectId?.uuidString
        self.company_id = task.companyId?.uuidString
        self.parent_task_id = task.parentTaskId?.uuidString
        self.location_id = task.locationId?.uuidString
        self.priority = task.priority.rawValue
        self.status = task.status.legacyValue
        self.assigned_to = task.assignedTo?.uuidString
        self.created_by = task.createdBy.uuidString
        self.start_date = task.startDate.map { ISO8601DateFormatter().string(from: $0) }
        self.due_date = task.dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.completed_at = task.completedAt.map { ISO8601DateFormatter().string(from: $0) }
        self.estimated_hours = task.estimatedHours
        self.actual_hours = task.actualHours
        self.progress = task.progress
        self.location = task.location
        self.safety_requirements = task.safetyRequirements
        self.materials_needed = task.materialsNeeded
        self.dependencies = task.dependencies
        self.instructions = task.instructions
        self.template_id = task.templateId?.uuidString
        self.created_at = ISO8601DateFormatter().string(from: task.createdAt)
        self.is_active = task.isActive
        self.assignee_can_edit = task.assigneeCanEdit
        self.assignee_can_complete = task.assigneeCanComplete
        self.assignee_can_leave = task.assigneeCanLeave
    }
}

struct TaskTeamAssignmentInsert: Codable {
    let id: String
    let task_id: String
    let team_id: String
    let assigned_at: String
    let assigned_by: String
    
    init(from assignment: TaskTeamAssignment) {
        self.id = assignment.id.uuidString
        self.task_id = assignment.taskId.uuidString
        self.team_id = assignment.teamId.uuidString
        self.assigned_at = ISO8601DateFormatter().string(from: assignment.assignedAt)
        self.assigned_by = assignment.assignedBy.uuidString
    }
}

struct TaskDrawingInsert: Codable {
    let id: String
    let task_id: String
    let title: String
    let description: String?
    let file_path: String
    let file_name: String
    let file_size: Int64
    let file_type: String
    let drawing_type: String
    let uploaded_by: String
    let created_at: String
    
    init(from drawing: TaskDrawing) {
        self.id = drawing.id.uuidString
        self.task_id = drawing.taskId.uuidString
        self.title = drawing.title
        self.description = drawing.description
        self.file_path = drawing.filePath
        self.file_name = drawing.fileName
        self.file_size = drawing.fileSize
        self.file_type = drawing.fileType
        self.drawing_type = drawing.drawingType.rawValue
        self.uploaded_by = drawing.uploadedBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: drawing.createdAt)
    }
}

struct TaskTemplateInsert: Codable {
    let id: String
    let name: String
    let description: String?
    let category_id: String?
    let default_priority: String
    let estimated_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let instructions: String?
    let created_by: String
    let created_at: String
    let is_active: Bool
    
    init(from template: TaskTemplate) {
        self.id = template.id.uuidString
        self.name = template.name
        self.description = template.description
        self.category_id = template.categoryId?.uuidString
        self.default_priority = template.defaultPriority.rawValue
        self.estimated_hours = template.estimatedHours
        self.location = template.location
        self.safety_requirements = template.safetyRequirements
        self.materials_needed = template.materialsNeeded
        self.instructions = template.instructions
        self.created_by = template.createdBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: template.createdAt)
        self.is_active = template.isActive
    }
}

struct TaskChecklistTemplateInsert: Codable {
    let id: String
    let template_id: String
    let item_text: String
    let is_required: Bool
    let sort_order: Int
    
    init(templateId: UUID, from item: TaskChecklistTemplate) {
        self.id = item.id.uuidString
        self.template_id = templateId.uuidString
        self.item_text = item.itemText
        self.is_required = item.isRequired
        self.sort_order = item.sortOrder
    }
}

struct FezerTaskUpdateInsert: Codable {
    let id: String
    let task_id: String
    let updated_by: String
    let update_type: String
    let content: String?
    let old_value: String?
    let new_value: String?
    let photo_url: String?
    let hours_logged: Double?
    let created_at: String
    
    init(from update: FezerTaskUpdate) {
        self.id = update.id.uuidString
        self.task_id = update.taskId.uuidString
        self.updated_by = update.updatedBy.uuidString
        self.update_type = update.updateType.rawValue
        self.content = update.content
        self.old_value = update.oldValue
        self.new_value = update.newValue
        self.photo_url = update.photoUrl
        self.hours_logged = update.hoursLogged
        self.created_at = ISO8601DateFormatter().string(from: update.createdAt)
    }
}

struct FezerTaskChecklistItemInsert: Codable {
    let id: String
    let task_id: String
    let item_text: String
    let is_completed: Bool
    let sort_order: Int
    let created_at: String
}

struct FezerTaskChecklistItemUpdate: Codable {
    let is_completed: Bool
    let completed_by: String?
    let completed_at: String?
}

struct FezerTaskChecklistItemTextUpdate: Codable {
    let item_text: String
}

struct FezerTaskChecklistItemAssignUpdate: Codable {
    let owner_id: String?
}

struct FezerTaskChecklistItemCommentUpdate: Codable {
    let comment: String?
}

// MARK: - Database Update Models

struct TaskUpdateData: Codable {
    let title: String?
    let description: String?
    let category_id: String?
    let project_id: String?
    let company_id: String?
    let location_id: String?
    let priority: String?
    let status: String?
    let assigned_to: String?
    let start_date: String?
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let progress: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let instructions: String?
    let template_id: String?
    let assignee_can_edit: Bool?
    let assignee_can_complete: Bool?
    let assignee_can_leave: Bool?
    let updated_at: String
    
    init(
        title: String? = nil,
        description: String? = nil,
        categoryId: UUID? = nil,
        projectId: UUID? = nil,
        companyId: UUID? = nil,
        locationId: UUID? = nil,
        priority: FezerTaskPriority? = nil,
        status: FezerTaskStatus? = nil,
        assignedTo: UUID? = nil,
        startDate: Date? = nil,
        dueDate: Date? = nil,
        completedAt: Date? = nil,
        estimatedHours: Double? = nil,
        actualHours: Double? = nil,
        progress: Double? = nil,
        location: String? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        dependencies: String? = nil,
        instructions: String? = nil,
        templateId: UUID? = nil,
        assigneeCanEdit: Bool? = nil,
        assigneeCanComplete: Bool? = nil,
        assigneeCanLeave: Bool? = nil
    ) {
        self.title = title
        self.description = description
        self.category_id = categoryId?.uuidString
        self.project_id = projectId?.uuidString
        self.company_id = companyId?.uuidString
        self.location_id = locationId?.uuidString
        self.priority = priority?.rawValue
        self.status = status?.legacyValue
        self.assigned_to = assignedTo?.uuidString
        self.start_date = startDate.map { ISO8601DateFormatter().string(from: $0) }
        self.due_date = dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.completed_at = completedAt.map { ISO8601DateFormatter().string(from: $0) }
        self.estimated_hours = estimatedHours
        self.actual_hours = actualHours
        self.progress = progress
        self.location = location
        self.safety_requirements = safetyRequirements
        self.materials_needed = materialsNeeded
        self.dependencies = dependencies
        self.instructions = instructions
        self.template_id = templateId?.uuidString
        self.assignee_can_edit = assigneeCanEdit
        self.assignee_can_complete = assigneeCanComplete
        self.assignee_can_leave = assigneeCanLeave
        self.updated_at = ISO8601DateFormatter().string(from: Date())
    }
}

// MARK: - Task Team Assignment Model
struct TaskTeamAssignment: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let teamId: UUID
    let assignedAt: Date
    let assignedBy: UUID
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        teamId: UUID,
        assignedAt: Date = Date(),
        assignedBy: UUID
    ) {
        self.id = id
        self.taskId = taskId
        self.teamId = teamId
        self.assignedAt = assignedAt
        self.assignedBy = assignedBy
    }
}

// MARK: - Task Drawing/Photo Model
struct TaskDrawing: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    var title: String
    var description: String?
    let filePath: String
    let fileName: String
    let fileSize: Int64
    let fileType: String
    var drawingType: TaskDrawingType
    let uploadedBy: UUID
    let createdAt: Date
    var updatedAt: Date?
    
    enum TaskDrawingType: String, Codable, CaseIterable {
        case beforePhoto = "before_photo"
        case afterPhoto = "after_photo"
        case progressPhoto = "progress_photo"
        case technicalDrawing = "technical_drawing"
        case reference = "reference"
        
        var displayName: String {
            switch self {
            case .beforePhoto:
                return "Before Photo"
            case .afterPhoto:
                return "After Photo"
            case .progressPhoto:
                return "Progress Photo"
            case .technicalDrawing:
                return "Technical Drawing"
            case .reference:
                return "Reference"
            }
        }
        
        var icon: String {
            switch self {
            case .beforePhoto:
                return "camera.badge.ellipsis"
            case .afterPhoto:
                return "camera.badge.checkmark"
            case .progressPhoto:
                return "camera.fill"
            case .technicalDrawing:
                return "doc.richtext"
            case .reference:
                return "doc.text.image"
            }
        }
    }
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        title: String,
        description: String? = nil,
        filePath: String,
        fileName: String,
        fileSize: Int64,
        fileType: String,
        drawingType: TaskDrawingType = .progressPhoto,
        uploadedBy: UUID,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.taskId = taskId
        self.title = title
        self.description = description
        self.filePath = filePath
        self.fileName = fileName
        self.fileSize = fileSize
        self.fileType = fileType
        self.drawingType = drawingType
        self.uploadedBy = uploadedBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Task Template Model
struct TaskTemplate: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    var categoryId: UUID?
    var defaultPriority: FezerTaskPriority
    var estimatedHours: Double?
    var location: String?
    var safetyRequirements: String?
    var materialsNeeded: String?
    var instructions: String?
    var checklist: [TaskChecklistTemplate]
    let createdBy: UUID
    let createdAt: Date
    var updatedAt: Date?
    var isActive: Bool
    
    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        categoryId: UUID? = nil,
        defaultPriority: FezerTaskPriority = .medium,
        estimatedHours: Double? = nil,
        location: String? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        instructions: String? = nil,
        checklist: [TaskChecklistTemplate] = [],
        createdBy: UUID,
        createdAt: Date = Date(),
        updatedAt: Date? = nil,
        isActive: Bool = true
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.categoryId = categoryId
        self.defaultPriority = defaultPriority
        self.estimatedHours = estimatedHours
        self.location = location
        self.safetyRequirements = safetyRequirements
        self.materialsNeeded = materialsNeeded
        self.instructions = instructions
        self.checklist = checklist
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isActive = isActive
    }
}

// MARK: - Task Checklist Template Model
struct TaskChecklistTemplate: Identifiable, Codable, Hashable {
    let id: UUID
    var itemText: String
    var isRequired: Bool
    var sortOrder: Int
    
    init(
        id: UUID = UUID(),
        itemText: String,
        isRequired: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.itemText = itemText
        self.isRequired = isRequired
        self.sortOrder = sortOrder
    }
}

// MARK: - Extensions for Database Conversion

extension TaskCategory {
    static func fromResponse(_ response: TaskCategoryResponse) -> TaskCategory? {
        guard let id = UUID(uuidString: response.id),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return TaskCategory(
            id: id,
            name: response.name,
            description: response.description,
            color: response.color,
            icon: response.icon,
            isActive: response.is_active,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

extension FezerTask {
    static func fromResponse(_ response: TaskResponse) -> FezerTask? {
        guard let id = UUID(uuidString: response.id),
              let priority = FezerTaskPriority(rawValue: response.priority),
              let createdBy = UUID(uuidString: response.created_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            print("❌ FezerTask.fromResponse: Failed to parse basic fields")
            print("   - ID: \(response.id)")
            print("   - Priority: \(response.priority)")
            print("   - Status: \(response.status)")
            print("   - Created By: \(response.created_by)")
            print("   - Created At: \(response.created_at)")
            return nil
        }
        
        // Handle legacy status values
        let status = FezerTaskStatus.fromLegacyStatus(response.status)
        
        let categoryId = response.category_id.flatMap { UUID(uuidString: $0) }
        let projectId = response.project_id.flatMap { UUID(uuidString: $0) }
        let parentTaskId = response.parent_task_id.flatMap { UUID(uuidString: $0) }
        let companyId = response.company_id.flatMap { UUID(uuidString: $0) }
        let assignedTo = response.assigned_to.flatMap { UUID(uuidString: $0) }
        let startDate = response.start_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let dueDate = response.due_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let completedAt = response.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        let locationId = response.location_id.flatMap { UUID(uuidString: $0) }
        
        return FezerTask(
            id: id,
            title: response.title,
            description: response.description,
            categoryId: categoryId,
            projectId: projectId,
            companyId: companyId,
            locationId: locationId,
            priority: priority,
            status: status,
            assignedTo: assignedTo,
            assignedTeams: [],
            createdBy: createdBy,
            startDate: startDate,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: response.estimated_hours,
            actualHours: response.actual_hours,
            progress: response.progress,
            location: response.location,
            safetyRequirements: response.safety_requirements,
            materialsNeeded: response.materials_needed,
            dependencies: response.dependencies,
            instructions: response.instructions,
            templateId: response.template_id.flatMap { UUID(uuidString: $0) },
            createdAt: createdAt,
            updatedAt: updatedAt,
            isActive: response.is_active,
            assigneeCanEdit: response.assignee_can_edit ?? false,
            assigneeCanComplete: response.assignee_can_complete ?? true,
            assigneeCanLeave: response.assignee_can_leave ?? false
        )
    }
}

extension TaskDetailed {
    static func fromResponse(_ response: TaskDetailedResponse) -> TaskDetailed? {
        guard let id = UUID(uuidString: response.id),
              let priority = FezerTaskPriority(rawValue: response.priority),
              let createdBy = UUID(uuidString: response.created_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            print("❌ TaskDetailed.fromResponse: Failed to parse basic fields")
            print("   - ID: \(response.id)")
            print("   - Priority: \(response.priority)")
            print("   - Status: \(response.status)")
            print("   - Created By: \(response.created_by)")
            print("   - Created At: \(response.created_at)")
            return nil
        }
        
        let status = FezerTaskStatus.fromLegacyStatus(response.status)
        
        let categoryId = response.category_id.flatMap { UUID(uuidString: $0) }
        let projectId = response.project_id.flatMap { UUID(uuidString: $0) }
        let parentTaskId = response.parent_task_id.flatMap { UUID(uuidString: $0) }
        let companyId = response.company_id.flatMap { UUID(uuidString: $0) }
        let locationId = response.location_id.flatMap { UUID(uuidString: $0) }
        let assignedTo = response.assigned_to.flatMap { UUID(uuidString: $0) }
        let startDate = response.start_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let dueDate = response.due_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let completedAt = response.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return TaskDetailed(
            id: id,
            title: response.title,
            description: response.description,
            categoryId: categoryId,
            projectId: projectId,
            companyId: companyId,
            locationId: locationId,
            priority: priority,
            status: status,
            assignedTo: assignedTo,
            createdBy: createdBy,
            startDate: startDate,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: response.estimated_hours,
            actualHours: response.actual_hours,
            progress: response.progress,
            location: response.location,
            safetyRequirements: response.safety_requirements,
            materialsNeeded: response.materials_needed,
            dependencies: response.dependencies,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isActive: response.is_active,
            categoryName: response.category_name,
            categoryColor: response.category_color,
            categoryIcon: response.category_icon,
            projectName: response.project_name,
            projectLocation: response.project_location,
            assignedFullName: response.assigned_full_name,
            creatorFullName: response.creator_full_name,
            companyName: response.company_name,
            locationName: response.location_name,
            locationCode: response.location_code,
            locationTypeName: response.location_type_name,
            locationPath: response.location_path,
            assigneeCanEdit: response.assignee_can_edit ?? false,
            assigneeCanComplete: response.assignee_can_complete ?? true,
            assigneeCanLeave: response.assignee_can_leave ?? false
        )
    }
}

extension FezerTaskUpdate {
    static func fromResponse(_ response: FezerTaskUpdateResponse) -> FezerTaskUpdate? {
        guard let id = UUID(uuidString: response.id),
              let taskId = UUID(uuidString: response.task_id),
              let updatedBy = UUID(uuidString: response.updated_by),
              let updateType = FezerTaskUpdateType(rawValue: response.update_type),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        return FezerTaskUpdate(
            id: id,
            taskId: taskId,
            updatedBy: updatedBy,
            updateType: updateType,
            content: response.content,
            oldValue: response.old_value,
            newValue: response.new_value,
            photoUrl: response.photo_url,
            hoursLogged: response.hours_logged,
            createdAt: createdAt
        )
    }
}

extension TaskStatistics {
    static func fromResponse(_ response: TaskStatisticsResponse) -> TaskStatistics {
        let projectId = response.project_id.flatMap { UUID(uuidString: $0) }
        
        return TaskStatistics(
            projectId: projectId,
            totalTasks: response.total_tasks,
            completedTasks: response.completed_tasks,
            activeTasks: response.active_tasks,
            upcomingTasks: response.upcoming_tasks,
            overdueTasks: response.overdue_tasks,
            urgentTasks: response.urgent_tasks
        )
    }
}

extension TaskAttachment {
    static func fromResponse(_ response: FezerTaskAttachmentResponse) -> TaskAttachment? {
        guard let id = UUID(uuidString: response.id),
              let taskId = UUID(uuidString: response.task_id),
              let uploadedBy = UUID(uuidString: response.uploaded_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        return TaskAttachment(
            id: id,
            taskId: taskId,
            fileName: response.file_name,
            filePath: response.file_path,
            fileType: response.file_type,
            fileSize: response.file_size,
            uploadedBy: uploadedBy,
            description: response.description,
            createdAt: createdAt
        )
    }
}

// MARK: - Spacetime Extensions

import SwiftUI

extension TaskDetailed {

    var spatialLabel: String? {
        if let path = locationPath, !path.isEmpty { return path }
        if let name = locationName, !name.isEmpty { return name }
        if let loc = location, !loc.isEmpty { return loc }
        if let projLoc = projectLocation, !projLoc.isEmpty { return projLoc }
        if let proj = projectName, !proj.isEmpty { return proj }
        return nil
    }

    var temporalLabel: String? {
        guard let due = dueDate else { return nil }
        if status == .completed { return nil }
        let now = Date()
        let delta = due.timeIntervalSince(now)

        if delta < 0 {
            let elapsed = -delta
            if elapsed < 3600 { return "\(Int(elapsed / 60))m overdue" }
            if elapsed < 86400 { return "\(Int(elapsed / 3600))h overdue" }
            return "\(Int(elapsed / 86400))d overdue"
        }

        if delta < 3600 { return "Due in \(max(1, Int(delta / 60)))m" }
        if delta < 86400 { return "Due in \(Int(delta / 3600))h" }

        let cal = Calendar.current
        if cal.isDateInTomorrow(due) {
            let f = DateFormatter(); f.dateFormat = "h:mm a"
            return "Due tomorrow, \(f.string(from: due))"
        }
        if cal.isDate(due, equalTo: now, toGranularity: .weekOfYear) {
            let f = DateFormatter(); f.dateFormat = "EEEE"
            return "Due \(f.string(from: due))"
        }
        let f = DateFormatter(); f.dateFormat = "MMM d"
        return "Due \(f.string(from: due))"
    }

    var temporalColor: Color {
        guard let due = dueDate, status != .completed else { return .secondary }
        let delta = due.timeIntervalSince(Date())
        if delta < 0 { return .red }
        if delta < 7200 { return .orange }
        return .secondary
    }

    var pathProgress: Double {
        guard let p = progress else { return 0 }
        return max(0, min(p / 100, 1))
    }

    var priorityDotColor: Color {
        switch priority {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }

    /// Task can be shared only when due date and location are set.
    var isShareable: Bool {
        dueDate != nil && locationId != nil
    }
} 