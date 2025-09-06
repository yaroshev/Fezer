import Foundation

// MARK: - Position Model
struct Position: Identifiable, Codable {
    let id: UUID
    let title: String
    let description: String?
    let department: String?
    let level: PositionLevel
    let createdBy: UUID
    let createdAt: Date
    let updatedAt: Date
    let isActive: Bool
    
    enum PositionLevel: String, Codable, CaseIterable {
        case entry = "entry"
        case mid = "mid"
        case senior = "senior"
        case executive = "executive"
        
        var displayName: String {
            switch self {
            case .entry:
                return "Entry Level"
            case .mid:
                return "Mid Level"
            case .senior:
                return "Senior Level"
            case .executive:
                return "Executive Level"
            }
        }
    }
    
    enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case department
        case level
        case createdBy = "created_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case isActive = "is_active"
    }
}

// MARK: - User Position Assignment Model
struct UserPositionAssignment: Identifiable, Codable {
    let id: UUID
    let userId: UUID
    let positionId: UUID
    let assignedBy: UUID
    let assignedAt: Date
    let isPrimary: Bool
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case positionId = "position_id"
        case assignedBy = "assigned_by"
        case assignedAt = "assigned_at"
        case isPrimary = "is_primary"
    }
}

// MARK: - Position with User Assignment Info
struct PositionWithUsers: Identifiable {
    let position: Position
    let assignedUsers: [User]
    let userCount: Int
    
    var id: UUID { position.id }
}

// MARK: - Database Request Models
struct PositionCreateRequest: Codable {
    let title: String
    let description: String?
    let department: String?
    let level: String
    let created_by: String
}

struct PositionUpdateRequest: Codable {
    let title: String?
    let description: String?
    let department: String?
    let level: String?
    let updated_at: String
}

struct UserPositionAssignmentRequest: Codable {
    let user_id: String
    let position_id: String
    let assigned_by: String
    let is_primary: Bool
}

struct PositionDeleteRequest: Codable {
    let is_active: Bool
    let updated_at: String
} 