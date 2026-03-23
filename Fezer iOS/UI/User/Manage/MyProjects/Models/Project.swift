import Foundation

// MARK: - Project Model
struct Project: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    var location: String?
    var assignedManagerId: UUID?
    var companyId: UUID?
    var isActive: Bool
    let createdAt: Date
    var updatedAt: Date?
    
    var managerName: String?
    
    var isPersonal: Bool { companyId == nil }
    
    init(id: UUID = UUID(), name: String, description: String? = nil, location: String? = nil, assignedManagerId: UUID? = nil, companyId: UUID? = nil, isActive: Bool = true, createdAt: Date = Date(), updatedAt: Date? = nil, managerName: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.location = location
        self.assignedManagerId = assignedManagerId
        self.companyId = companyId
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.managerName = managerName
    }
}

// MARK: - Database Response Models
struct ProjectResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let location: String?
    let assigned_manager_id: String?
    let company_id: String?
    let is_active: Bool
    let created_at: String
}

// Enhanced Project Response with Manager Info
struct ProjectWithManagerResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let location: String?
    let assigned_manager_id: String?
    let company_id: String?
    let is_active: Bool
    let created_at: String
    let manager: ManagerInfo?
    
    struct ManagerInfo: Codable {
        let first_name: String?
        let last_name: String?
    }
}

// MARK: - Database Insert/Update Models
struct ProjectInsert: Codable {
    let id: String
    let name: String
    let description: String?
    let location: String?
    let assigned_manager_id: String?
    let company_id: String?
    let is_active: Bool
    let created_at: String
}

struct ProjectUpdate: Codable {
    let name: String?
    let description: String?
    let location: String?
    let assigned_manager_id: String?
    let company_id: String?
    let is_active: Bool?
    
    init(name: String? = nil, description: String? = nil, location: String? = nil, assignedManagerId: UUID? = nil, companyId: UUID? = nil, isActive: Bool? = nil) {
        self.name = name
        self.description = description
        self.location = location
        self.assigned_manager_id = assignedManagerId?.uuidString
        self.company_id = companyId?.uuidString
        self.is_active = isActive
    }
}

// MARK: - Project Extensions
extension Project {
    var displayName: String {
        return name
    }
    
    var displayLocation: String {
        return location ?? "No location specified"
    }
    
    var formattedCreatedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
    
    var statusText: String {
        isActive ? "Active" : "Inactive"
    }
    
    var statusColor: String {
        isActive ? "green" : "gray"
    }
} 