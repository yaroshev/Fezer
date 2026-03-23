import Foundation
import Supabase

class ProjectSupabaseService {
    static let shared = ProjectSupabaseService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Fetch Single Project
    /// Fetch a single project by id. Returns nil if not found or on decode mismatch.
    func fetchProject(id: UUID) async throws -> Project? {
        let response = try await supabase
            .from("projects")
            .select("""
                id, name, description, location, assigned_manager_id, company_id, is_active, created_at,
                manager:assigned_manager_id(first_name, last_name)
            """)
            .eq("id", value: id.uuidString)
            .limit(1)
            .single()
            .execute()

        if let record = try? JSONDecoder().decode(ProjectWithManagerResponse.self, from: response.data) {
            guard
                let pid = UUID(uuidString: record.id),
                let createdAt = ISO8601DateFormatter().date(from: record.created_at)
            else { return nil }
            let assignedManagerId = record.assigned_manager_id.flatMap { UUID(uuidString: $0) }
            let companyId = record.company_id.flatMap { UUID(uuidString: $0) }
            let managerName = record.manager.flatMap { manager in
                let first = manager.first_name ?? ""
                let last = manager.last_name ?? ""
                let full = "\(first) \(last)".trimmingCharacters(in: .whitespaces)
                return full.isEmpty ? nil : full
            }
            return Project(
                id: pid,
                name: record.name,
                description: record.description,
                location: record.location,
                assignedManagerId: assignedManagerId,
                companyId: companyId,
                isActive: record.is_active,
                createdAt: createdAt,
                updatedAt: nil,
                managerName: managerName
            )
        }

        if let record = try? JSONDecoder().decode(ProjectResponse.self, from: response.data) {
            guard
                let pid = UUID(uuidString: record.id),
                let createdAt = ISO8601DateFormatter().date(from: record.created_at)
            else { return nil }
            let assignedManagerId = record.assigned_manager_id.flatMap { UUID(uuidString: $0) }
            let companyId = record.company_id.flatMap { UUID(uuidString: $0) }
            return Project(
                id: pid,
                name: record.name,
                description: record.description,
                location: record.location,
                assignedManagerId: assignedManagerId,
                companyId: companyId,
                isActive: record.is_active,
                createdAt: createdAt,
                updatedAt: nil
            )
        }

        return nil
    }
    
    // MARK: - Fetch Projects
    func fetchProjects(includeInactive: Bool = false) async throws -> [Project] {
        print("Fetching projects (includeInactive: \(includeInactive))")
        
        let response = if !includeInactive {
            try await supabase
                .from("projects")
                .select("""
                    id, name, description, location, assigned_manager_id, company_id, is_active, created_at,
                    manager:assigned_manager_id(first_name, last_name)
                """)
                .eq("is_active", value: true)
                .order("created_at", ascending: false)
                .execute()
        } else {
            try await supabase
                .from("projects")
                .select("""
                    id, name, description, location, assigned_manager_id, company_id, is_active, created_at,
                    manager:assigned_manager_id(first_name, last_name)
                """)
                .order("created_at", ascending: false)
                .execute()
        }
        
        if let projectRecords = try? JSONDecoder().decode([ProjectWithManagerResponse].self, from: response.data) {
            return projectRecords.compactMap { record in
                guard 
                    let id = UUID(uuidString: record.id),
                    let createdAt = ISO8601DateFormatter().date(from: record.created_at)
                else {
                    return nil
                }
                
                let assignedManagerId = record.assigned_manager_id.flatMap { UUID(uuidString: $0) }
                let companyId = record.company_id.flatMap { UUID(uuidString: $0) }
                let managerName = record.manager.flatMap { manager in
                    let firstName = manager.first_name ?? ""
                    let lastName = manager.last_name ?? ""
                    return "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
                }
                
                return Project(
                    id: id,
                    name: record.name,
                    description: record.description,
                    location: record.location,
                    assignedManagerId: assignedManagerId,
                    companyId: companyId,
                    isActive: record.is_active,
                    createdAt: createdAt,
                    updatedAt: nil,
                    managerName: managerName?.isEmpty == false ? managerName : nil
                )
            }
        } else if let projectRecords = try? JSONDecoder().decode([ProjectResponse].self, from: response.data) {
            return projectRecords.compactMap { record in
                guard 
                    let id = UUID(uuidString: record.id),
                    let createdAt = ISO8601DateFormatter().date(from: record.created_at)
                else {
                    return nil
                }
                
                let assignedManagerId = record.assigned_manager_id.flatMap { UUID(uuidString: $0) }
                let companyId = record.company_id.flatMap { UUID(uuidString: $0) }
                
                return Project(
                    id: id,
                    name: record.name,
                    description: record.description,
                    location: record.location,
                    assignedManagerId: assignedManagerId,
                    companyId: companyId,
                    isActive: record.is_active,
                    createdAt: createdAt,
                    updatedAt: nil
                )
            }
        } else {
            print("Failed to decode project records")
            return []
        }
    }
    
    // MARK: - Create Project
    func createProject(_ project: Project) async throws {
        print("Creating project: \(project.name)")
        
        let projectData = ProjectInsert(
            id: project.id.uuidString,
            name: project.name,
            description: project.description,
            location: project.location,
            assigned_manager_id: project.assignedManagerId?.uuidString,
            company_id: project.companyId?.uuidString,
            is_active: project.isActive,
            created_at: ISO8601DateFormatter().string(from: project.createdAt)
        )
        
        let _ = try await supabase
            .from("projects")
            .insert(projectData)
            .execute()
        
        print("Created project successfully")
    }
    
    // MARK: - Update Project
    func updateProject(_ project: Project) async throws {
        print("Updating project: \(project.id)")
        
        let updateData = ProjectUpdate(
            name: project.name,
            description: project.description,
            location: project.location,
            assignedManagerId: project.assignedManagerId,
            companyId: project.companyId,
            isActive: project.isActive
        )
        
        let _ = try await supabase
            .from("projects")
            .update(updateData)
            .eq("id", value: project.id.uuidString)
            .execute()
        
        print("Updated project successfully")
    }
    
    // MARK: - Delete Project (Soft Delete)
    func deleteProject(id: UUID) async throws {
        print("Soft deleting project: \(id)")
        
        let updateData = ProjectUpdate(isActive: false)
        
        let _ = try await supabase
            .from("projects")
            .update(updateData)
            .eq("id", value: id.uuidString)
            .execute()
        
        print("Soft deleted project successfully")
    }
    
    // MARK: - Hard Delete Project
    func hardDeleteProject(id: UUID) async throws {
        print("Hard deleting project: \(id)")
        
        // First check if project has any attendance records
        let attendanceCheck = try await supabase
            .from("attendance")
            .select("id")
            .eq("project_id", value: id.uuidString)
            .limit(1)
            .execute()
        
        let attendanceRecords = try? JSONDecoder().decode([[String: String]].self, from: attendanceCheck.data)
        
        if let records = attendanceRecords, !records.isEmpty {
            throw ProjectError.hasAttendanceRecords
        }
        
        // If no attendance records, proceed with hard delete
        let _ = try await supabase
            .from("projects")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
        
        print("Hard deleted project successfully")
    }
    
    // MARK: - Search Projects
    func searchProjects(query: String, includeInactive: Bool = false) async throws -> [Project] {
        print("Searching projects with query: \(query)")
        
        let response = if !includeInactive {
            try await supabase
                .from("projects")
                .select("*")
                .or("name.ilike.%\(query)%,location.ilike.%\(query)%,description.ilike.%\(query)%")
                .eq("is_active", value: true)
                .order("created_at", ascending: false)
                .execute()
        } else {
            try await supabase
                .from("projects")
                .select("*")
                .or("name.ilike.%\(query)%,location.ilike.%\(query)%,description.ilike.%\(query)%")
                .order("created_at", ascending: false)
                .execute()
        }
        
        guard let projectRecords = try? JSONDecoder().decode([ProjectResponse].self, from: response.data) else {
            print("Failed to decode search results")
            return []
        }
        
        return projectRecords.compactMap { record in
            guard 
                let id = UUID(uuidString: record.id),
                let createdAt = ISO8601DateFormatter().date(from: record.created_at)
            else {
                return nil
            }
            
            let companyId = record.company_id.flatMap { UUID(uuidString: $0) }
            
            return Project(
                id: id,
                name: record.name,
                description: record.description,
                location: record.location,
                companyId: companyId,
                isActive: record.is_active,
                createdAt: createdAt,
                updatedAt: nil
            )
        }
    }
}

// MARK: - Errors
enum ProjectError: LocalizedError {
    case hasAttendanceRecords
    case projectNotFound
    case invalidData
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .hasAttendanceRecords:
            return "Cannot delete project. It has associated attendance records. Use soft delete instead."
        case .projectNotFound:
            return "Project not found."
        case .invalidData:
            return "Invalid project data."
        case .networkError:
            return "Network error. Please check your connection and try again."
        }
    }
} 