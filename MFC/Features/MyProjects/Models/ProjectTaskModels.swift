import Foundation

// MARK: - Project Task Photo Model
struct ProjectTaskPhoto: Identifiable, Codable, Hashable {
    let id: UUID
    let projectId: UUID
    var title: String
    var description: String?
    let photoUrl: String
    let uploadedBy: UUID
    let createdAt: Date
    var updatedAt: Date?
    
    init(id: UUID = UUID(), projectId: UUID, title: String, description: String? = nil, photoUrl: String, uploadedBy: UUID, createdAt: Date = Date(), updatedAt: Date? = nil) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.description = description
        self.photoUrl = photoUrl
        self.uploadedBy = uploadedBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Project Task Model
struct ProjectTask: Identifiable, Codable, Hashable {
    let id: UUID
    let taskPhotoId: UUID
    let projectId: UUID
    var title: String
    var description: String
    var priority: TaskPriority
    var status: TaskStatus
    var assignedTo: UUID?
    var dueDate: Date?
    var annotationX: Double // Touch coordinate X on photo (0.0 to 1.0)
    var annotationY: Double // Touch coordinate Y on photo (0.0 to 1.0)
    let createdBy: UUID
    let createdAt: Date
    var updatedAt: Date?
    var completedAt: Date?
    
    // Computed properties
    var isOverdue: Bool {
        guard let dueDate = dueDate else { return false }
        return Date() > dueDate && status != .completed
    }
    
    var formattedDueDate: String? {
        guard let dueDate = dueDate else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: dueDate)
    }
    
    init(id: UUID = UUID(), taskPhotoId: UUID, projectId: UUID, title: String, description: String, priority: TaskPriority = .medium, status: TaskStatus = .notStarted, assignedTo: UUID? = nil, dueDate: Date? = nil, annotationX: Double, annotationY: Double, createdBy: UUID, createdAt: Date = Date(), updatedAt: Date? = nil, completedAt: Date? = nil) {
        self.id = id
        self.taskPhotoId = taskPhotoId
        self.projectId = projectId
        self.title = title
        self.description = description
        self.priority = priority
        self.status = status
        self.assignedTo = assignedTo
        self.dueDate = dueDate
        self.annotationX = annotationX
        self.annotationY = annotationY
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
    }
}

// MARK: - Task Priority Enum
enum TaskPriority: String, Codable, CaseIterable {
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
}

// MARK: - Task Status Enum
enum TaskStatus: String, Codable, CaseIterable {
    case notStarted = "not_started"
    case inProgress = "in_progress"
    case completed = "completed"
    case onHold = "on_hold"
    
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
            return "orange"
        }
    }
}

// MARK: - Task Update Model
struct TaskUpdate: Identifiable, Codable, Hashable {
    let id: UUID
    let taskId: UUID
    let updatedBy: UUID
    let updateType: TaskUpdateType
    var notes: String?
    var photoUrl: String? // Progress photo
    let createdAt: Date
    
    init(id: UUID = UUID(), taskId: UUID, updatedBy: UUID, updateType: TaskUpdateType, notes: String? = nil, photoUrl: String? = nil, createdAt: Date = Date()) {
        self.id = id
        self.taskId = taskId
        self.updatedBy = updatedBy
        self.updateType = updateType
        self.notes = notes
        self.photoUrl = photoUrl
        self.createdAt = createdAt
    }
}

// MARK: - Task Update Type Enum
enum TaskUpdateType: String, Codable, CaseIterable {
    case statusChange = "status_change"
    case progressUpdate = "progress_update"
    case comment = "comment"
    case photoUpdate = "photo_update"
    
    var displayName: String {
        switch self {
        case .statusChange:
            return "Status Changed"
        case .progressUpdate:
            return "Progress Update"
        case .comment:
            return "Comment Added"
        case .photoUpdate:
            return "Photo Added"
        }
    }
}

// MARK: - Database Response Models
struct ProjectTaskPhotoResponse: Codable {
    let id: String
    let project_id: String
    let title: String
    let description: String?
    let photo_url: String
    let uploaded_by: String
    let created_at: String
    let updated_at: String?
}

struct ProjectTaskResponse: Codable {
    let id: String
    let task_photo_id: String
    let project_id: String
    let title: String
    let description: String
    let priority: String
    let status: String
    let assigned_to: String?
    let due_date: String?
    let annotation_x: Double
    let annotation_y: Double
    let created_by: String
    let created_at: String
    let updated_at: String?
    let completed_at: String?
}

struct TaskUpdateResponse: Codable {
    let id: String
    let task_id: String
    let updated_by: String
    let update_type: String
    let notes: String?
    let photo_url: String?
    let created_at: String
}

// MARK: - Database Insert Models
struct ProjectTaskPhotoInsert: Codable {
    let id: String
    let project_id: String
    let title: String
    let description: String?
    let photo_url: String
    let uploaded_by: String
    let created_at: String
    
    init(from photo: ProjectTaskPhoto) {
        self.id = photo.id.uuidString
        self.project_id = photo.projectId.uuidString
        self.title = photo.title
        self.description = photo.description
        self.photo_url = photo.photoUrl
        self.uploaded_by = photo.uploadedBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: photo.createdAt)
    }
}

struct ProjectTaskInsert: Codable {
    let id: String
    let task_photo_id: String
    let project_id: String
    let title: String
    let description: String
    let priority: String
    let status: String
    let assigned_to: String?
    let due_date: String?
    let annotation_x: Double
    let annotation_y: Double
    let created_by: String
    let created_at: String
    
    init(from task: ProjectTask) {
        self.id = task.id.uuidString
        self.task_photo_id = task.taskPhotoId.uuidString
        self.project_id = task.projectId.uuidString
        self.title = task.title
        self.description = task.description
        self.priority = task.priority.rawValue
        self.status = task.status.rawValue
        self.assigned_to = task.assignedTo?.uuidString
        self.due_date = task.dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.annotation_x = task.annotationX
        self.annotation_y = task.annotationY
        self.created_by = task.createdBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: task.createdAt)
    }
}

struct TaskUpdateInsert: Codable {
    let id: String
    let task_id: String
    let updated_by: String
    let update_type: String
    let notes: String?
    let photo_url: String?
    let created_at: String
    
    init(from update: TaskUpdate) {
        self.id = update.id.uuidString
        self.task_id = update.taskId.uuidString
        self.updated_by = update.updatedBy.uuidString
        self.update_type = update.updateType.rawValue
        self.notes = update.notes
        self.photo_url = update.photoUrl
        self.created_at = ISO8601DateFormatter().string(from: update.createdAt)
    }
}

// MARK: - Database Update Models
struct ProjectTaskUpdate: Codable {
    let title: String?
    let description: String?
    let priority: String?
    let status: String?
    let assigned_to: String?
    let due_date: String?
    let updated_at: String?
    let completed_at: String?
    
    init(title: String? = nil, description: String? = nil, priority: TaskPriority? = nil, status: TaskStatus? = nil, assignedTo: UUID? = nil, dueDate: Date? = nil, completedAt: Date? = nil) {
        self.title = title
        self.description = description
        self.priority = priority?.rawValue
        self.status = status?.rawValue
        self.assigned_to = assignedTo?.uuidString
        self.due_date = dueDate.map { ISO8601DateFormatter().string(from: $0) }
        self.updated_at = ISO8601DateFormatter().string(from: Date())
        self.completed_at = completedAt.map { ISO8601DateFormatter().string(from: $0) }
    }
}

// MARK: - Extensions for Database Conversion
extension ProjectTaskPhoto {
    static func fromResponse(_ response: ProjectTaskPhotoResponse) -> ProjectTaskPhoto? {
        guard let id = UUID(uuidString: response.id),
              let projectId = UUID(uuidString: response.project_id),
              let uploadedBy = UUID(uuidString: response.uploaded_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return ProjectTaskPhoto(
            id: id,
            projectId: projectId,
            title: response.title,
            description: response.description,
            photoUrl: response.photo_url,
            uploadedBy: uploadedBy,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

extension ProjectTask {
    static func fromResponse(_ response: ProjectTaskResponse) -> ProjectTask? {
        guard let id = UUID(uuidString: response.id),
              let taskPhotoId = UUID(uuidString: response.task_photo_id),
              let projectId = UUID(uuidString: response.project_id),
              let priority = TaskPriority(rawValue: response.priority),
              let status = TaskStatus(rawValue: response.status),
              let createdBy = UUID(uuidString: response.created_by),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        let assignedTo = response.assigned_to.flatMap { UUID(uuidString: $0) }
        let dueDate = response.due_date.flatMap { ISO8601DateFormatter().date(from: $0) }
        let updatedAt = response.updated_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        let completedAt = response.completed_at.flatMap { ISO8601DateFormatter().date(from: $0) }
        
        return ProjectTask(
            id: id,
            taskPhotoId: taskPhotoId,
            projectId: projectId,
            title: response.title,
            description: response.description,
            priority: priority,
            status: status,
            assignedTo: assignedTo,
            dueDate: dueDate,
            annotationX: response.annotation_x,
            annotationY: response.annotation_y,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedAt: updatedAt,
            completedAt: completedAt
        )
    }
}

extension TaskUpdate {
    static func fromResponse(_ response: TaskUpdateResponse) -> TaskUpdate? {
        guard let id = UUID(uuidString: response.id),
              let taskId = UUID(uuidString: response.task_id),
              let updatedBy = UUID(uuidString: response.updated_by),
              let updateType = TaskUpdateType(rawValue: response.update_type),
              let createdAt = ISO8601DateFormatter().date(from: response.created_at) else {
            return nil
        }
        
        return TaskUpdate(
            id: id,
            taskId: taskId,
            updatedBy: updatedBy,
            updateType: updateType,
            notes: response.notes,
            photoUrl: response.photo_url,
            createdAt: createdAt
        )
    }
} 