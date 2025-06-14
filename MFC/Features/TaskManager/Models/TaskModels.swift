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

// MARK: - MFC Task Model (renamed to avoid conflicts with MyProjects feature)
struct MFCTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var description: String?
    var categoryId: UUID?
    var projectId: UUID?
    var priority: MFCTaskPriority
    var status: MFCTaskStatus
    var assignedTo: UUID?
    let createdBy: UUID
    var dueDate: Date?
    var completedAt: Date?
    var estimatedHours: Double?
    var actualHours: Double?
    var location: String?
    var safetyRequirements: String?
    var materialsNeeded: String?
    var dependencies: String?
    let createdAt: Date
    var updatedAt: Date?
    var isActive: Bool
    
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
    
    init(
        id: UUID = UUID(),
        title: String,
        description: String? = nil,
        categoryId: UUID? = nil,
        projectId: UUID? = nil,
        priority: MFCTaskPriority = .medium,
        status: MFCTaskStatus = .notStarted,
        assignedTo: UUID? = nil,
        createdBy: UUID,
        dueDate: Date? = nil,
        completedAt: Date? = nil,
        estimatedHours: Double? = nil,
        actualHours: Double? = nil,
        location: String? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        dependencies: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil,
        isActive: Bool = true
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.categoryId = categoryId
        self.projectId = projectId
        self.priority = priority
        self.status = status
        self.assignedTo = assignedTo
        self.createdBy = createdBy
        self.dueDate = dueDate
        self.completedAt = completedAt
        self.estimatedHours = estimatedHours
        self.actualHours = actualHours
        self.location = location
        self.safetyRequirements = safetyRequirements
        self.materialsNeeded = materialsNeeded
        self.dependencies = dependencies
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isActive = isActive
    }
}

// MARK: - MFC Task Priority Enum
enum MFCTaskPriority: String, Codable, CaseIterable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    case urgent = "urgent"
    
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
        }
    }
    
    var sortOrder: Int {
        switch self {
        case .urgent: return 4
        case .high: return 3
        case .medium: return 2
        case .low: return 1
        }
    }
}

// MARK: - MFC Task Status Enum
enum MFCTaskStatus: String, Codable, CaseIterable {
    case notStarted = "not_started"
    case inProgress = "in_progress"
    case completed = "completed"
    case onHold = "on_hold"
    case cancelled = "cancelled"
    
    var displayName: String {
        switch self {
        case .notStarted:
            return "Not Started"
        case .inProgress:
            return "In Progress"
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
        case .notStarted:
            return "gray"
        case .inProgress:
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
        case .inProgress: return 4
        case .notStarted: return 3
        case .onHold: return 2
        case .completed: return 1
        case .cancelled: return 0
        }
    }
    
    var icon: String {
        switch self {
        case .notStarted:
            return "circle"
        case .inProgress:
            return "play.circle.fill"
        case .completed:
            return "checkmark.circle.fill"
        case .onHold:
            return "pause.circle.fill"
        case .cancelled:
            return "xmark.circle.fill"
        }
    }
}

// MARK: - MFC Task Update Model
struct MFCTaskUpdate: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let updatedBy: UUID
    var updateType: MFCTaskUpdateType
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
        updateType: MFCTaskUpdateType,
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

// MARK: - MFC Task Update Type Enum
enum MFCTaskUpdateType: String, Codable, CaseIterable {
    case comment = "comment"
    case statusChange = "status_change"
    case assignment = "assignment"
    case progress = "progress"
    case photo = "photo"
    case completion = "completion"
    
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
    var sortOrder: Int
    let createdAt: Date
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        itemText: String,
        isCompleted: Bool = false,
        completedBy: UUID? = nil,
        completedAt: Date? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.itemText = itemText
        self.isCompleted = isCompleted
        self.completedBy = completedBy
        self.completedAt = completedAt
        self.sortOrder = sortOrder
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
    var priority: MFCTaskPriority
    var status: MFCTaskStatus
    var assignedTo: UUID?
    let createdBy: UUID
    var dueDate: Date?
    var completedAt: Date?
    var estimatedHours: Double?
    var actualHours: Double?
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
    var assignedFullName: String?
    var creatorFullName: String?
    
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
}

// MARK: - Task Statistics Model
struct TaskStatistics: Codable {
    let projectId: UUID?
    let totalTasks: Int
    let completedTasks: Int
    let inProgressTasks: Int
    let notStartedTasks: Int
    let overdueTasks: Int
    let urgentTasks: Int
    
    var completionPercentage: Double {
        guard totalTasks > 0 else { return 0 }
        return Double(completedTasks) / Double(totalTasks) * 100
    }
    
    var progressPercentage: Double {
        guard totalTasks > 0 else { return 0 }
        return Double(completedTasks + inProgressTasks) / Double(totalTasks) * 100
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

// Task Response
struct TaskResponse: Codable {
    let id: String
    let title: String
    let description: String?
    let category_id: String?
    let project_id: String?
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let created_at: String
    let updated_at: String?
    let is_active: Bool
}

// Task Detailed Response
struct TaskDetailedResponse: Codable {
    let id: String
    let title: String
    let description: String?
    let category_id: String?
    let project_id: String?
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let created_at: String
    let updated_at: String?
    let is_active: Bool
    let category_name: String?
    let category_color: String?
    let category_icon: String?
    let project_name: String?
    let assigned_full_name: String?
    let creator_full_name: String?
}

// MFC Task Update Response
struct MFCTaskUpdateResponse: Codable {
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

// MFC Task Attachment Response
struct MFCTaskAttachmentResponse: Codable {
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

// MFC Task Checklist Item Response
struct MFCTaskChecklistItemResponse: Codable {
    let id: String
    let task_id: String
    let item_text: String
    let is_completed: Bool
    let completed_by: String?
    let completed_at: String?
    let sort_order: Int
    let created_at: String
}

// Task Statistics Response
struct TaskStatisticsResponse: Codable {
    let project_id: String?
    let total_tasks: Int
    let completed_tasks: Int
    let in_progress_tasks: Int
    let not_started_tasks: Int
    let overdue_tasks: Int
    let urgent_tasks: Int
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
    let priority: String
    let status: String
    let assigned_to: String?
    let created_by: String
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let created_at: String
    let is_active: Bool
    
    init(from task: MFCTask) {
        self.id = task.id.uuidString
        self.title = task.title
        self.description = task.description
        self.category_id = task.categoryId?.uuidString
        self.project_id = task.projectId?.uuidString
        self.priority = task.priority.rawValue
        self.status = task.status.rawValue
        self.assigned_to = task.assignedTo?.uuidString
        self.created_by = task.createdBy.uuidString
        self.due_date = task.dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.completed_at = task.completedAt.map { ISO8601DateFormatter().string(from: $0) }
        self.estimated_hours = task.estimatedHours
        self.actual_hours = task.actualHours
        self.location = task.location
        self.safety_requirements = task.safetyRequirements
        self.materials_needed = task.materialsNeeded
        self.dependencies = task.dependencies
        self.created_at = ISO8601DateFormatter().string(from: task.createdAt)
        self.is_active = task.isActive
    }
}

struct MFCTaskUpdateInsert: Codable {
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
    
    init(from update: MFCTaskUpdate) {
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

struct MFCTaskChecklistItemInsert: Codable {
    let id: String
    let task_id: String
    let item_text: String
    let is_completed: Bool
    let sort_order: Int
    let created_at: String
}

struct MFCTaskChecklistItemUpdate: Codable {
    let is_completed: Bool
    let completed_by: String?
    let completed_at: String?
}

// MARK: - Database Update Models

struct TaskUpdateData: Codable {
    let title: String?
    let description: String?
    let category_id: String?
    let priority: String?
    let status: String?
    let assigned_to: String?
    let due_date: String?
    let completed_at: String?
    let estimated_hours: Double?
    let actual_hours: Double?
    let location: String?
    let safety_requirements: String?
    let materials_needed: String?
    let dependencies: String?
    let updated_at: String
    
    init(
        title: String? = nil,
        description: String? = nil,
        categoryId: UUID? = nil,
        priority: MFCTaskPriority? = nil,
        status: MFCTaskStatus? = nil,
        assignedTo: UUID? = nil,
        dueDate: Date? = nil,
        completedAt: Date? = nil,
        estimatedHours: Double? = nil,
        actualHours: Double? = nil,
        location: String? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        dependencies: String? = nil
    ) {
        self.title = title
        self.description = description
        self.category_id = categoryId?.uuidString
        self.priority = priority?.rawValue
        self.status = status?.rawValue
        self.assigned_to = assignedTo?.uuidString
        self.due_date = dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.completed_at = completedAt.map { ISO8601DateFormatter().string(from: $0) }
        self.estimated_hours = estimatedHours
        self.actual_hours = actualHours
        self.location = location
        self.safety_requirements = safetyRequirements
        self.materials_needed = materialsNeeded
        self.dependencies = dependencies
        self.updated_at = ISO8601DateFormatter().string(from: Date())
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

extension MFCTask {
    static func fromResponse(_ response: TaskResponse) -> MFCTask? {
        guard let id = UUID(uuidString: response.id),
              let priority = MFCTaskPriority(rawValue: response.priority),
              let status = MFCTaskStatus(rawValue: response.status),
              let createdBy = UUID(uuidString: response.created_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        let categoryId = response.category_id.flatMap { UUID(uuidString: $0) }
        let projectId = response.project_id.flatMap { UUID(uuidString: $0) }
        let assignedTo = response.assigned_to.flatMap { UUID(uuidString: $0) }
        let dueDate = response.due_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let completedAt = response.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return MFCTask(
            id: id,
            title: response.title,
            description: response.description,
            categoryId: categoryId,
            projectId: projectId,
            priority: priority,
            status: status,
            assignedTo: assignedTo,
            createdBy: createdBy,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: response.estimated_hours,
            actualHours: response.actual_hours,
            location: response.location,
            safetyRequirements: response.safety_requirements,
            materialsNeeded: response.materials_needed,
            dependencies: response.dependencies,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isActive: response.is_active
        )
    }
}

extension TaskDetailed {
    static func fromResponse(_ response: TaskDetailedResponse) -> TaskDetailed? {
        guard let id = UUID(uuidString: response.id),
              let priority = MFCTaskPriority(rawValue: response.priority),
              let status = MFCTaskStatus(rawValue: response.status),
              let createdBy = UUID(uuidString: response.created_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        let categoryId = response.category_id.flatMap { UUID(uuidString: $0) }
        let projectId = response.project_id.flatMap { UUID(uuidString: $0) }
        let assignedTo = response.assigned_to.flatMap { UUID(uuidString: $0) }
        let dueDate = response.due_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let completedAt = response.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return TaskDetailed(
            id: id,
            title: response.title,
            description: response.description,
            categoryId: categoryId,
            projectId: projectId,
            priority: priority,
            status: status,
            assignedTo: assignedTo,
            createdBy: createdBy,
            dueDate: dueDate,
            completedAt: completedAt,
            estimatedHours: response.estimated_hours,
            actualHours: response.actual_hours,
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
            assignedFullName: response.assigned_full_name,
            creatorFullName: response.creator_full_name
        )
    }
}

extension MFCTaskUpdate {
    static func fromResponse(_ response: MFCTaskUpdateResponse) -> MFCTaskUpdate? {
        guard let id = UUID(uuidString: response.id),
              let taskId = UUID(uuidString: response.task_id),
              let updatedBy = UUID(uuidString: response.updated_by),
              let updateType = MFCTaskUpdateType(rawValue: response.update_type),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        return MFCTaskUpdate(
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
            inProgressTasks: response.in_progress_tasks,
            notStartedTasks: response.not_started_tasks,
            overdueTasks: response.overdue_tasks,
            urgentTasks: response.urgent_tasks
        )
    }
} 