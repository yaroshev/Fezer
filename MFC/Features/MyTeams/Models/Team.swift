import Foundation

// MARK: - Team Model
struct Team: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    let createdAt: Date
    let createdBy: UUID
    var updatedAt: Date
    
    // Additional information (loaded separately)
    var createdByName: String?
    var memberCount: Int = 0
    var leaderId: UUID?
    var leaderName: String?
    
    init(id: UUID = UUID(), name: String, description: String? = nil, createdAt: Date = Date(), createdBy: UUID, updatedAt: Date = Date(), createdByName: String? = nil, memberCount: Int = 0, leaderId: UUID? = nil, leaderName: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.createdAt = createdAt
        self.createdBy = createdBy
        self.updatedAt = updatedAt
        self.createdByName = createdByName
        self.memberCount = memberCount
        self.leaderId = leaderId
        self.leaderName = leaderName
    }
}

// MARK: - Team Member Model
struct TeamMember: Identifiable, Codable, Hashable {
    let id: UUID
    let teamId: UUID
    let userId: UUID
    var role: TeamRole
    let joinedAt: Date
    
    // User information (loaded separately)
    var firstName: String?
    var lastName: String?
    var email: String?
    var userRole: User.UserRole?
    
    init(id: UUID = UUID(), teamId: UUID, userId: UUID, role: TeamRole = .member, joinedAt: Date = Date(), firstName: String? = nil, lastName: String? = nil, email: String? = nil, userRole: User.UserRole? = nil) {
        self.id = id
        self.teamId = teamId
        self.userId = userId
        self.role = role
        self.joinedAt = joinedAt
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.userRole = userRole
    }
    
    var displayName: String {
        if let first = firstName, let last = lastName {
            return "\(first) \(last)"
        } else if let first = firstName {
            return first
        } else if let email = email {
            return email
        } else {
            return "Unknown User"
        }
    }
    
    var formattedJoinedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: joinedAt)
    }
}

// MARK: - Project Team Assignment Model
struct ProjectTeamAssignment: Identifiable, Codable, Hashable {
    let id: UUID
    let projectId: UUID
    let teamId: UUID
    let assignedAt: Date
    let assignedBy: UUID
    
    // Additional information (loaded separately)
    var teamName: String?
    var projectName: String?
    var assignedByName: String?
    
    init(id: UUID = UUID(), projectId: UUID, teamId: UUID, assignedAt: Date = Date(), assignedBy: UUID, teamName: String? = nil, projectName: String? = nil, assignedByName: String? = nil) {
        self.id = id
        self.projectId = projectId
        self.teamId = teamId
        self.assignedAt = assignedAt
        self.assignedBy = assignedBy
        self.teamName = teamName
        self.projectName = projectName
        self.assignedByName = assignedByName
    }
}

// MARK: - Team Role Enum
enum TeamRole: String, Codable, CaseIterable {
    case leader = "leader"
    case member = "member"
    
    var displayName: String {
        switch self {
        case .leader:
            return "Leader"
        case .member:
            return "Member"
        }
    }
    
    var iconName: String {
        switch self {
        case .leader:
            return "star.fill"
        case .member:
            return "person.fill"
        }
    }
    
    var color: String {
        switch self {
        case .leader:
            return "orange"
        case .member:
            return "blue"
        }
    }
}

// MARK: - Database Response Models
struct TeamResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let created_at: String
    let created_by: String
    let updated_at: String
}

struct TeamWithCreatorResponse: Codable {
    let id: String
    let name: String
    let description: String?
    let created_by: String
    let created_at: String
    let updated_at: String
    let creator: UserInfo?
    
    struct UserInfo: Codable {
        let first_name: String?
        let last_name: String?
    }
}

struct TeamMemberResponse: Codable {
    let id: String
    let team_id: String
    let user_id: String
    let role: String
    let joined_at: String
}

struct TeamMemberWithUserResponse: Codable {
    let id: String
    let team_id: String
    let user_id: String
    let role: String
    let joined_at: String
    let user: UserInfo?
    
    struct UserInfo: Codable {
        let first_name: String?
        let last_name: String?
        let email: String?
        let role: String?
    }
}

struct ProjectTeamResponse: Codable {
    let id: String
    let project_id: String
    let team_id: String
    let assigned_at: String
    let assigned_by: String
}

struct ProjectTeamWithDetailsResponse: Codable {
    let id: String
    let project_id: String
    let team_id: String
    let assigned_at: String
    let assigned_by: String
    let team: TeamInfo?
    let project: ProjectInfo?
    let assigner: AssignerInfo?
    
    struct TeamInfo: Codable {
        let name: String
    }
    
    struct ProjectInfo: Codable {
        let name: String
    }
    
    struct AssignerInfo: Codable {
        let first_name: String?
        let last_name: String?
    }
}

// MARK: - Database Insert/Update Models
struct TeamInsert: Codable {
    let id: String
    let name: String
    let description: String?
    let created_by: String
    let created_at: String
    let updated_at: String
}

struct TeamUpdate: Codable {
    let name: String?
    let description: String?
    let updated_at: String
}

struct TeamMemberInsert: Codable {
    let id: String
    let team_id: String
    let user_id: String
    let role: String
    let joined_at: String
}

struct ProjectTeamInsert: Codable {
    let id: String
    let project_id: String
    let team_id: String
    let assigned_at: String
    let assigned_by: String
}

// MARK: - Team Extensions
extension Team {
    var displayName: String {
        return name
    }
    
    var displayDescription: String {
        return description ?? "No description"
    }
    
    var formattedCreatedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
    
    var memberCountText: String {
        return memberCount == 1 ? "1 member" : "\(memberCount) members"
    }
}

extension TeamMember {
    var roleDisplayName: String {
        return role.displayName
    }
}

struct TeamMemberRoleUpdate: Codable {
    let role: String
} 