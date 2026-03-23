import Foundation
import Supabase
import SwiftUI

/// Executes commands parsed from AI responses. Full CRUD for projects, tasks, and queries.
@MainActor
class AICommandExecutor {
    static let shared = AICommandExecutor()
    
    private let projectService = ProjectSupabaseService.shared
    private let taskService = TaskService.shared
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    /// Execute a parsed command
    func execute(_ command: AICommand) async throws -> String {
        switch command.type {
        case .createProject:
            return try await createProject(command)
        case .createTask:
            return try await createTask(command)
        case .assignTask:
            return try await assignTask(command)
        case .listProjects:
            return try await listProjects(command)
        case .listTasks:
            return try await listTasks(command)
        case .completeTask:
            return try await completeTask(command)
        case .updateTask:
            return try await updateTask(command)
        case .deleteTask:
            return try await deleteTask(command)
        case .unknown:
            return "I can create, list, update, and complete projects and tasks. Try: 'List my projects' or 'Create a task \"Pour concrete\" in Downtown Office and assign to John.'"
        }
    }
    
    // MARK: - Create
    
    private func createProject(_ command: AICommand) async throws -> String {
        guard let name = command.parameters["name"] as? String else {
            return "I need a project name to create a project."
        }
        
        let location = command.parameters["location"] as? String
        let description = command.parameters["description"] as? String
        
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a project."
        }
        
        let tenantId = try await getTenantId(for: currentUser.id)
        
        struct ProjectInsertWithTenant: Codable {
            let id: String
            let name: String
            let description: String?
            let location: String?
            let assigned_manager_id: String?
            let is_active: Bool
            let created_at: String
            let tenant_id: String
        }
        
        let projectData = ProjectInsertWithTenant(
            id: UUID().uuidString,
            name: name,
            description: description,
            location: location,
            assigned_manager_id: nil,
            is_active: true,
            created_at: ISO8601DateFormatter().string(from: Date()),
            tenant_id: tenantId
        )
        
        let _ = try await supabase
            .from("projects")
            .insert(projectData)
            .execute()
        
        let locationText = location.map { " at \($0)" } ?? ""
        return "✅ Created project \"\(name)\"\(locationText)."
    }
    
    private func createTask(_ command: AICommand) async throws -> String {
        guard let title = command.parameters["title"] as? String else {
            return "I need a task title to create a task."
        }
        
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a task."
        }
        
        let tenantId = try await getTenantId(for: currentUser.id)
        
        var projectId: UUID? = nil
        if let projectName = command.parameters["project"] as? String {
            let projects = try await projectService.fetchProjects()
            if let project = projects.first(where: { $0.name.localizedCaseInsensitiveContains(projectName) }) {
                projectId = project.id
            } else {
                return "I couldn't find a project named \"\(projectName)\". Please specify an existing project."
            }
        } else if let projectAddress = command.parameters["projectAddress"] as? String {
            let projects = try await projectService.fetchProjects()
            if let project = projects.first(where: { ($0.location ?? "").localizedCaseInsensitiveContains(projectAddress) }) {
                projectId = project.id
            } else {
                return "I couldn't find a project at \"\(projectAddress)\". Please specify an existing project."
            }
        }
        
        let description = command.parameters["description"] as? String
        let priority = command.parameters["priority"] as? String ?? "medium"
        let dueDateString = command.parameters["dueDate"] as? String
        
        let taskPriority: FezerTaskPriority
        switch priority.lowercased() {
        case "extreme": taskPriority = .extreme
        case "urgent", "high": taskPriority = .urgent
        case "low": taskPriority = .low
        default: taskPriority = .medium
        }
        
        struct TaskInsertWithTenant: Codable {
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
            let progress: Double?
            let location: String?
            let safety_requirements: String?
            let materials_needed: String?
            let dependencies: String?
            let instructions: String?
            let template_id: String?
            let created_at: String
            let is_active: Bool
            let tenant_id: String
        }
        
        let taskId = UUID().uuidString
        var dueDateParsed: String? = nil
        if let dueDateString = dueDateString,
           let dueDate = ISO8601DateFormatter().date(from: dueDateString) {
            dueDateParsed = ISO8601DateFormatter().string(from: dueDate)
        }
        
        let taskInsert = TaskInsertWithTenant(
            id: taskId,
            title: title,
            description: description,
            category_id: nil,
            project_id: projectId?.uuidString,
            priority: taskPriority.rawValue,
            status: "pending",
            assigned_to: nil,
            created_by: currentUser.id.uuidString,
            due_date: dueDateParsed,
            completed_at: nil,
            estimated_hours: nil,
            actual_hours: nil,
            progress: nil,
            location: nil,
            safety_requirements: nil,
            materials_needed: nil,
            dependencies: nil,
            instructions: nil,
            template_id: nil,
            created_at: ISO8601DateFormatter().string(from: Date()),
            is_active: true,
            tenant_id: tenantId
        )
        
        let _ = try await supabase
            .schema("api")
            .from("tasks")
            .insert(taskInsert)
            .execute()
        
        if let personName = command.parameters["person"] as? String {
            if let assignedUserId = try? await findUserId(byName: personName) {
                let taskUpdate = TaskUpdateData(assignedTo: assignedUserId)
                let _ = try await supabase
                    .schema("api")
                    .from("tasks")
                    .update(taskUpdate)
                    .eq("id", value: taskId)
                    .execute()
                let displayName = try await getUserDisplayName(userId: assignedUserId)
                let projectText = projectId != nil ? " in the project" : ""
                return "✅ Created task \"\(title)\"\(projectText) and assigned it to \(displayName)."
            }
            let projectText = projectId != nil ? " in the project" : ""
            return "✅ Created task \"\(title)\"\(projectText). ⚠️ Could not find person \"\(personName)\" to assign."
        }
        
        let projectText = projectId != nil ? " in the project" : ""
        return "✅ Created task \"\(title)\"\(projectText)."
    }
    
    private func assignTask(_ command: AICommand) async throws -> String {
        guard let taskTitle = command.parameters["task"] as? String,
              let personName = command.parameters["person"] as? String else {
            return "I need a task title and person name to assign a task."
        }
        
        let tasks = try await taskService.fetchTasks(includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskTitle) }) else {
            return "I couldn't find a task named \"\(taskTitle)\"."
        }
        
        guard let assignedUserId = try? await findUserId(byName: personName) else {
            return "I couldn't find a person named \"\(personName)\"."
        }
        
        let taskUpdate = TaskUpdateData(assignedTo: assignedUserId)
        let _ = try await supabase
            .schema("api")
            .from("tasks")
            .update(taskUpdate)
            .eq("id", value: task.id.uuidString)
            .execute()
        
        let displayName = try await getUserDisplayName(userId: assignedUserId)
        return "✅ Assigned task \"\(task.title)\" to \(displayName)."
    }
    
    // MARK: - Read (List)
    
    private func listProjects(_ command: AICommand) async throws -> String {
        let projects = try await projectService.fetchProjects()
        if projects.isEmpty {
            return "You have no projects yet. Say \"Create a project called [name]\" to get started."
        }
        let lines = projects.prefix(15).map { p in
            let loc = p.location.map { " @ \($0)" } ?? ""
            return "• \(p.name)\(loc)"
        }
        let more = projects.count > 15 ? "\n…and \(projects.count - 15) more." : ""
        return "You have \(projects.count) project(s):\n\(lines.joined(separator: "\n"))\(more)"
    }
    
    private func listTasks(_ command: AICommand) async throws -> String {
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to see tasks."
        }
        
        let includeCompleted = (command.parameters["includeCompleted"] as? Bool) ?? false
        let tasks: [TaskDetailed]
        
        if let projectName = command.parameters["project"] as? String {
            let projects = try await projectService.fetchProjects()
            guard let project = projects.first(where: { $0.name.localizedCaseInsensitiveContains(projectName) }) else {
                return "I couldn't find a project named \"\(projectName)\"."
            }
            tasks = try await taskService.fetchTasks(projectId: project.id, includeCompleted: includeCompleted)
        } else if command.parameters["mine"] as? Bool == true || (command.parameters["assignedTo"] as? String)?.lowercased() == "me" {
            tasks = try await taskService.getMyTasks(userId: currentUser.id, includeCompleted: includeCompleted)
        } else {
            tasks = try await taskService.fetchTasks(includeCompleted: includeCompleted)
        }
        
        if tasks.isEmpty {
            return "No tasks found."
        }
        
        let lines = tasks.prefix(12).map { t in
            let assignee = t.assignedFullName.map { " → \($0)" } ?? ""
            return "• \(t.title) (\(t.status.displayName))\(assignee)"
        }
        let more = tasks.count > 12 ? "\n…and \(tasks.count - 12) more." : ""
        return "\(tasks.count) task(s):\n\(lines.joined(separator: "\n"))\(more)"
    }
    
    // MARK: - Update
    
    private func completeTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to complete."
        }
        
        let tasks = try await taskService.fetchTasks(includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }
        
        let hoursLogged = command.parameters["hoursLogged"] as? Double
        try await taskService.completeTask(id: task.id, hoursLogged: hoursLogged)
        return "✅ Marked \"\(task.title)\" as completed."
    }
    
    private func updateTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to update."
        }
        
        let tasks = try await taskService.fetchTasks(includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }
        
        var newTitle = task.title
        var newStatus = task.status
        var newAssignedTo = task.assignedTo
        
        if let t = command.parameters["title"] as? String { newTitle = t }
        if let s = command.parameters["status"] as? String {
            if let st = FezerTaskStatus(rawValue: s.lowercased()) {
                newStatus = st
            } else {
                newStatus = FezerTaskStatus.fromLegacyStatus(s)
            }
        }
        if let personName = command.parameters["person"] as? String,
           let userId = try? await findUserId(byName: personName) {
            newAssignedTo = userId
        }
        
        let taskToUpdate = FezerTask(
            id: task.id,
            title: newTitle,
            description: task.description,
            categoryId: task.categoryId,
            projectId: task.projectId,
            priority: task.priority,
            status: newStatus,
            assignedTo: newAssignedTo,
            assignedTeams: [],
            createdBy: task.createdBy,
            dueDate: task.dueDate,
            completedAt: task.completedAt,
            estimatedHours: task.estimatedHours,
            actualHours: task.actualHours,
            progress: task.progress,
            location: task.location,
            safetyRequirements: task.safetyRequirements,
            materialsNeeded: task.materialsNeeded,
            dependencies: task.dependencies,
            instructions: nil,
            templateId: nil,
            createdAt: task.createdAt,
            updatedAt: task.updatedAt,
            isActive: task.isActive
        )
        
        _ = try await taskService.updateTask(taskToUpdate)
        return "✅ Updated task \"\(task.title)\"."
    }
    
    private func deleteTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to delete."
        }
        
        let tasks = try await taskService.fetchTasks(includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }
        
        try await taskService.deleteTask(id: task.id)
        return "✅ Deleted task \"\(task.title)\"."
    }
    
    // MARK: - Helpers
    
    private func getTenantId(for userId: UUID) async throws -> String {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("tenant_id")
            .eq("id", value: userId.uuidString)
            .single()
            .execute()
        
        if let data = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any],
           let tenantId = data["tenant_id"] as? String {
            return tenantId
        }
        throw AIError.missingTenantId
    }
    
    private func findUserId(byName name: String) async throws -> UUID {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("id")
            .or("first_name.ilike.%\(name)%,last_name.ilike.%\(name)%,email.ilike.%\(name)%")
            .limit(5)
            .execute()
        
        guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
              let first = arr.first,
              let idStr = first["id"] as? String,
              let uuid = UUID(uuidString: idStr) else {
            throw AIError.executionFailed("User not found: \(name)")
        }
        return uuid
    }
    
    private func getUserDisplayName(userId: UUID) async throws -> String {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("first_name, last_name")
            .eq("id", value: userId.uuidString)
            .single()
            .execute()
        
        if let data = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any] {
            let first = (data["first_name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let last = (data["last_name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let full = "\(first) \(last)".trimmingCharacters(in: .whitespaces)
            return full.isEmpty ? "User" : full
        }
        return "User"
    }
}

// MARK: - Models

struct AICommand {
    let type: AICommandType
    let parameters: [String: Any]
    
    enum AICommandType {
        case createProject
        case createTask
        case assignTask
        case listProjects
        case listTasks
        case completeTask
        case updateTask
        case deleteTask
        case unknown
    }
}

enum AIError: LocalizedError {
    case missingTenantId
    case invalidCommand
    case executionFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .missingTenantId:
            return "Unable to determine your organization."
        case .invalidCommand:
            return "Invalid command format."
        case .executionFailed(let message):
            return "Command execution failed: \(message)"
        }
    }
}
