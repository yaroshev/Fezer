import Foundation

// MARK: - Team Model
struct Team: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    let createdAt: Date
    let createdBy: UUID
    var updatedAt: Date
    var companyId: UUID?
    var companyName: String?

    var createdByName: String?
    var memberCount: Int = 0
    var leaderId: UUID?
    var leaderName: String?

    init(id: UUID = UUID(), name: String, description: String? = nil, createdAt: Date = Date(), createdBy: UUID, updatedAt: Date = Date(), companyId: UUID? = nil, companyName: String? = nil, createdByName: String? = nil, memberCount: Int = 0, leaderId: UUID? = nil, leaderName: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.createdAt = createdAt
        self.createdBy = createdBy
        self.updatedAt = updatedAt
        self.companyId = companyId
        self.companyName = companyName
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

    var firstName: String?
    var lastName: String?
    var email: String?
    var userRole: User.UserRole?
    var avatarUrl: String?

    init(id: UUID = UUID(), teamId: UUID, userId: UUID, role: TeamRole = .member, joinedAt: Date = Date(), firstName: String? = nil, lastName: String? = nil, email: String? = nil, userRole: User.UserRole? = nil, avatarUrl: String? = nil) {
        self.id = id
        self.teamId = teamId
        self.userId = userId
        self.role = role
        self.joinedAt = joinedAt
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.userRole = userRole
        self.avatarUrl = avatarUrl
    }

    var displayName: String {
        if let first = firstName, let last = lastName {
            return "\(first) \(last)"
        } else if let first = firstName {
            return first
        } else if let email = email {
            return email
        }
        return "Unknown User"
    }

    var formattedJoinedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: joinedAt)
    }

    var fullAvatarUrl: String? {
        guard let avatarUrl = avatarUrl else { return nil }
        if avatarUrl.hasPrefix("http") { return avatarUrl }
        return "\(SupabaseService.shared.supabaseURL.absoluteString)/storage/v1/object/public/avatars/\(avatarUrl)"
    }
}

// MARK: - Project Team Assignment Model
struct ProjectTeamAssignment: Identifiable, Codable, Hashable {
    let id: UUID
    let projectId: UUID
    let teamId: UUID
    let assignedAt: Date
    let assignedBy: UUID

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

// MARK: - Team Role
enum TeamRole: String, Codable, CaseIterable {
    case leader = "leader"
    case member = "member"

    var displayName: String {
        switch self {
        case .leader: return "Leader"
        case .member: return "Member"
        }
    }

    var iconName: String {
        switch self {
        case .leader: return "star.fill"
        case .member: return "person.fill"
        }
    }

    var color: String {
        switch self {
        case .leader: return "orange"
        case .member: return "blue"
        }
    }
}

// MARK: - Extensions

extension Team {
    var displayName: String { name }
    var displayDescription: String { description ?? "No description" }

    var formattedCreatedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }

    var memberCountText: String {
        memberCount == 1 ? "1 member" : "\(memberCount) members"
    }
}

extension TeamMember {
    var roleDisplayName: String { role.displayName }
}
