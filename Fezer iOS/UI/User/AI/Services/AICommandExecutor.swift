import Foundation
import Supabase
import SwiftUI

/// Executes commands parsed from AI responses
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
        case .unknown:
            return "I can create projects, create/assign tasks, or answer quick stats. For example: ‘Create task \"Pour concrete\" in Downtown Office and assign to John.’"
        }
    }
    
    // MARK: - Command Handlers
    
    private func createProject(_ command: AICommand) async throws -> String {
        guard let name = command.parameters["name"] as? String else {
            return "I need a project name to create a project."
        }
        
        let location = command.parameters["location"] as? String
        let description = command.parameters["description"] as? String
        
        // Get current user for tenant_id
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a project."
        }
        
        // Get tenant_id from current user
        let tenantId = try await getTenantId(for: currentUser.id)
        
        let project = Project(
            name: name,
            description: description,
            location: location,
            isActive: true
        )
        
        // Create ProjectInsert
        let projectInsert = ProjectInsert(
            id: project.id.uuidString,
            name: project.name,
            description: description,
            location: location,
            assigned_manager_id: nil,
            is_active: true,
            created_at: ISO8601DateFormatter().string(from: project.createdAt)
        )
        
        // Use raw JSON insert to include tenant_id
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
            id: projectInsert.id,
            name: projectInsert.name,
            description: projectInsert.description,
            location: projectInsert.location,
            assigned_manager_id: projectInsert.assigned_manager_id,
            is_active: projectInsert.is_active,
            created_at: projectInsert.created_at,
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
        
        // Get current user
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a task."
        }
        
        let tenantId = try await getTenantId(for: currentUser.id)
        
        // Find project if specified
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
            if let project = projects.first(where: { project in
                guard let location = project.location else { return false }
                return location.localizedCaseInsensitiveContains(projectAddress)
            }) {
                projectId = project.id
            } else {
                return "I couldn't find a project at \"\(projectAddress)\". Please specify an existing project."
            }
        }
        
        let description = command.parameters["description"] as? String
        let priority = command.parameters["priority"] as? String ?? "medium"
        let dueDateString = command.parameters["dueDate"] as? String
        
        // Parse priority
        let taskPriority: FezerTaskPriority
        switch priority.lowercased() {
        case "urgent", "high":
            taskPriority = .urgent
        case "low":
            taskPriority = .low
        default:
            taskPriority = .medium
        }
        
        // Create task insert data with tenant_id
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
        var dueDateString_parsed: String? = nil
        if let dueDateString = dueDateString {
            let formatter = ISO8601DateFormatter()
            if let dueDate = formatter.date(from: dueDateString) {
                dueDateString_parsed = formatter.string(from: dueDate)
            }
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
            due_date: dueDateString_parsed,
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
        
        // If person is specified, assign the task
        if let personName = command.parameters["person"] as? String {
            // Find the person
            let userResponse = try await supabase
                .schema("api")
                .from("users")
                .select("id, first_name, last_name, email")
                .or("first_name.ilike.%\(personName)%,last_name.ilike.%\(personName)%,email.ilike.%\(personName)%")
                .limit(10)
                .execute()
            
            if let usersArray = try? JSONSerialization.jsonObject(with: userResponse.data) as? [[String: Any]],
               let userData = usersArray.first,
               let userId = userData["id"] as? String {
                // Assign the task using TaskUpdateData
                guard let assignedUserId = UUID(uuidString: userId) else {
                    let projectText = projectId != nil ? " in the project" : ""
                    return "✅ Created task \"\(title)\"\(projectText). ⚠️ Invalid user ID."
                }
                let taskUpdate = TaskUpdateData(assignedTo: assignedUserId)
                let _ = try await supabase
                    .schema("api")
                    .from("tasks")
                    .update(taskUpdate)
                    .eq("id", value: taskId)
                    .execute()
                
                let personDisplayName = ((userData["first_name"] as? String ?? "") + " " + (userData["last_name"] as? String ?? "")).trimmingCharacters(in: .whitespaces)
                let projectText = projectId != nil ? " in the project" : ""
                return "✅ Created task \"\(title)\"\(projectText) and assigned it to \(personDisplayName.isEmpty ? personName : personDisplayName)."
            } else {
                let projectText = projectId != nil ? " in the project" : ""
                return "✅ Created task \"\(title)\"\(projectText). ⚠️ Could not find person \"\(personName)\" to assign."
            }
        }
        
        let projectText = projectId != nil ? " in the project" : ""
        return "✅ Created task \"\(title)\"\(projectText)."
    }
    
    private func assignTask(_ command: AICommand) async throws -> String {
        guard let taskTitle = command.parameters["task"] as? String,
              let personName = command.parameters["person"] as? String else {
            return "I need a task title and person name to assign a task."
        }
        
        // Find the task
        let tasks = try await taskService.fetchTasks(includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskTitle) }) else {
            return "I couldn't find a task named \"\(taskTitle)\"."
        }
        
        // Find the person
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("id, first_name, last_name, email")
            .or("first_name.ilike.%\(personName)%,last_name.ilike.%\(personName)%,email.ilike.%\(personName)%")
            .limit(10)
            .execute()
        
        guard let usersArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
              let userData = usersArray.first,
              let userId = userData["id"] as? String else {
            return "I couldn't find a person named \"\(personName)\"."
        }
        
        // Update task assignment using TaskUpdateData
        guard let assignedUserId = UUID(uuidString: userId) else {
            return "Invalid user ID."
        }
        
        let taskUpdate = TaskUpdateData(assignedTo: assignedUserId)
        let _ = try await supabase
            .schema("api")
            .from("tasks")
            .update(taskUpdate)
            .eq("id", value: task.id.uuidString)
            .execute()
        
        let personDisplayName = (userData["first_name"] as? String ?? "") + " " + (userData["last_name"] as? String ?? "")
        return "✅ Assigned task \"\(task.title)\" to \(personDisplayName.trimmingCharacters(in: .whitespaces))."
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
}

// MARK: - Models

struct AICommand {
    let type: AICommandType
    let parameters: [String: Any]
    
    enum AICommandType {
        case createProject
        case createTask
        case assignTask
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
