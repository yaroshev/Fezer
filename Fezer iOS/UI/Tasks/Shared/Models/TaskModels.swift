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

// MARK: - Fezer Task Model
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

    var assigneeCanEdit: Bool
    var assigneeCanComplete: Bool
    var assigneeCanLeave: Bool
    var assigneeCanInvite: Bool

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

    var statusColor: String { status.color }
    var priorityColor: String { priority.color }
    var hasTeamAssignment: Bool { !assignedTeams.isEmpty }
    var hasIndividualAssignment: Bool { assignedTo != nil }
    var isAssigned: Bool { hasIndividualAssignment || hasTeamAssignment }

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
        assigneeCanLeave: Bool = false,
        assigneeCanInvite: Bool = false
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
        self.assigneeCanInvite = assigneeCanInvite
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
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        case .urgent: return "Urgent"
        case .extreme: return "Extreme"
        }
    }

    var color: String {
        switch self {
        case .low: return "green"
        case .medium: return "blue"
        case .high: return "orange"
        case .urgent: return "red"
        case .extreme: return "red"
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
    case pendingCompletionReview = "pending_completion_review"

    var displayName: String {
        switch self {
        case .upcoming: return "Upcoming"
        case .active: return "Active"
        case .completed: return "Completed"
        case .onHold: return "On Hold"
        case .cancelled: return "Cancelled"
        case .pendingCompletionReview: return "Awaiting confirmation"
        }
    }

    var color: String {
        switch self {
        case .upcoming: return "orange"
        case .active: return "blue"
        case .completed: return "green"
        case .onHold: return "yellow"
        case .cancelled: return "red"
        case .pendingCompletionReview: return "teal"
        }
    }

    var sortOrder: Int {
        switch self {
        case .active: return 4
        case .upcoming: return 3
        case .onHold: return 2
        case .pendingCompletionReview: return 2
        case .completed: return 1
        case .cancelled: return 0
        }
    }

    var icon: String {
        switch self {
        case .upcoming: return "clock.fill"
        case .active: return "play.circle.fill"
        case .completed: return "checkmark.circle.fill"
        case .onHold: return "pause.circle.fill"
        case .cancelled: return "xmark.circle.fill"
        case .pendingCompletionReview: return "person.crop.circle.badge.questionmark"
        }
    }

    /// Statuses the user can pick from the task detail menu (not workflow-only states).
    static var userSelectableStatuses: [FezerTaskStatus] {
        allCases.filter { $0 != .pendingCompletionReview }
    }

    static func fromLegacyStatus(_ legacyStatus: String) -> FezerTaskStatus {
        switch legacyStatus {
        case "not_started": return .upcoming
        case "in_progress": return .active
        default: return FezerTaskStatus(rawValue: legacyStatus) ?? .upcoming
        }
    }

    var legacyValue: String {
        switch self {
        case .upcoming: return "not_started"
        case .active: return "in_progress"
        default: return self.rawValue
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
        case .comment: return "Comment"
        case .statusChange: return "Status Changed"
        case .assignment: return "Assignment"
        case .progress: return "Progress Update"
        case .photo: return "Photo Added"
        case .completion: return "Completed"
        case .issue: return "Issue"
        case .workSession: return "Work Session"
        }
    }

    var icon: String {
        switch self {
        case .comment: return "text.bubble"
        case .statusChange: return "arrow.triangle.2.circlepath"
        case .assignment: return "person.badge.plus"
        case .progress: return "chart.line.uptrend.xyaxis"
        case .photo: return "camera"
        case .completion: return "checkmark.circle"
        case .issue: return "exclamationmark.circle"
        case .workSession: return "timer"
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

    var assigneeCanEdit: Bool = false
    var assigneeCanComplete: Bool = true
    var assigneeCanLeave: Bool = false
    var assigneeCanInvite: Bool = false

    var assignedUserDisplayName: String? { assignedFullName }
    var creatorDisplayName: String { creatorFullName ?? "Unknown User" }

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

    var statusColor: String { status.color }
    var priorityColor: String { priority.color }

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

// MARK: - Task Team Assignment Model
struct TaskTeamAssignment: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let teamId: UUID
    let assignedAt: Date
    let assignedBy: UUID

    init(id: UUID = UUID(), taskId: UUID, teamId: UUID, assignedAt: Date = Date(), assignedBy: UUID) {
        self.id = id; self.taskId = taskId; self.teamId = teamId
        self.assignedAt = assignedAt; self.assignedBy = assignedBy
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
            case .beforePhoto: return "Before Photo"
            case .afterPhoto: return "After Photo"
            case .progressPhoto: return "Progress Photo"
            case .technicalDrawing: return "Technical Drawing"
            case .reference: return "Reference"
            }
        }

        var icon: String {
            switch self {
            case .beforePhoto: return "camera.badge.ellipsis"
            case .afterPhoto: return "camera.badge.checkmark"
            case .progressPhoto: return "camera.fill"
            case .technicalDrawing: return "doc.richtext"
            case .reference: return "doc.text.image"
            }
        }
    }

    init(
        id: UUID = UUID(), taskId: UUID, title: String, description: String? = nil,
        filePath: String, fileName: String, fileSize: Int64, fileType: String,
        drawingType: TaskDrawingType = .progressPhoto, uploadedBy: UUID,
        createdAt: Date = Date(), updatedAt: Date? = nil
    ) {
        self.id = id; self.taskId = taskId; self.title = title
        self.description = description; self.filePath = filePath
        self.fileName = fileName; self.fileSize = fileSize; self.fileType = fileType
        self.drawingType = drawingType; self.uploadedBy = uploadedBy
        self.createdAt = createdAt; self.updatedAt = updatedAt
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
        id: UUID = UUID(), name: String, description: String? = nil,
        categoryId: UUID? = nil, defaultPriority: FezerTaskPriority = .medium,
        estimatedHours: Double? = nil, location: String? = nil,
        safetyRequirements: String? = nil, materialsNeeded: String? = nil,
        instructions: String? = nil, checklist: [TaskChecklistTemplate] = [],
        createdBy: UUID, createdAt: Date = Date(), updatedAt: Date? = nil, isActive: Bool = true
    ) {
        self.id = id; self.name = name; self.description = description
        self.categoryId = categoryId; self.defaultPriority = defaultPriority
        self.estimatedHours = estimatedHours; self.location = location
        self.safetyRequirements = safetyRequirements; self.materialsNeeded = materialsNeeded
        self.instructions = instructions; self.checklist = checklist
        self.createdBy = createdBy; self.createdAt = createdAt
        self.updatedAt = updatedAt; self.isActive = isActive
    }
}

// MARK: - Task Checklist Template Model
struct TaskChecklistTemplate: Identifiable, Codable, Hashable {
    let id: UUID
    var itemText: String
    var isRequired: Bool
    var sortOrder: Int

    init(id: UUID = UUID(), itemText: String, isRequired: Bool = false, sortOrder: Int = 0) {
        self.id = id; self.itemText = itemText
        self.isRequired = isRequired; self.sortOrder = sortOrder
    }
}
