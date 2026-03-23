import Foundation

struct User: Codable, Identifiable, Hashable {
    let id: UUID
    let email: String
    let firstName: String?
    let lastName: String?
    let role: UserRole
    let phoneNumber: String?
    let avatarUrl: String?
    let dateOfBirth: Date?
    let bio: String?
    let department: String?
    let position: String?
    let companyName: String?
    let startDate: Date?
    let deactivatedAt: Date?
    
    // Convenience initializer for backward compatibility
    init(
        id: UUID,
        email: String,
        firstName: String? = nil,
        lastName: String? = nil,
        role: UserRole,
        phoneNumber: String? = nil,
        avatarUrl: String? = nil,
        dateOfBirth: Date? = nil,
        bio: String? = nil,
        department: String? = nil,
        position: String? = nil,
        companyName: String? = nil,
        startDate: Date? = nil,
        deactivatedAt: Date? = nil
    ) {
        self.id = id
        self.email = email
        self.firstName = firstName
        self.lastName = lastName
        self.role = role
        self.phoneNumber = phoneNumber
        self.avatarUrl = avatarUrl
        self.dateOfBirth = dateOfBirth
        self.bio = bio
        self.department = department
        self.position = position
        self.companyName = companyName
        self.startDate = startDate
        self.deactivatedAt = deactivatedAt
    }
    
    // Computed property for display name
    var displayName: String {
        if let firstName = firstName, let lastName = lastName {
            return "\(firstName) \(lastName)"
        } else if let firstName = firstName {
            return firstName
        } else if let lastName = lastName {
            return lastName
        } else {
            return email.components(separatedBy: "@").first ?? email
        }
    }
    
    // Computed property for full avatar URL
    var fullAvatarUrl: String? {
        guard let avatarUrl = avatarUrl else { return nil }
        if avatarUrl.hasPrefix("http") {
            return avatarUrl
        }
        return "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/\(avatarUrl)"
    }
    
    enum UserRole: String, Codable, CaseIterable {
        case user
        case developer

        var displayName: String {
            switch self {
            case .user:
                return "User"
            case .developer:
                return "Developer"
            }
        }

        // Backward-compatible decoding for legacy roles
        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let raw = (try? container.decode(String.self))?.lowercased() ?? "user"
            switch raw {
            case "developer":
                self = .developer
            case "user", "admin", "employee", "client":
                self = .user
            default:
                self = .user
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(self.rawValue)
        }
    }
    
    enum CodingKeys: String, CodingKey {
        case id
        case email
        case firstName = "first_name"
        case lastName = "last_name"
        case role
        case phoneNumber = "phone_number"
        case avatarUrl = "avatar_url"
        case dateOfBirth = "date_of_birth"
        case bio
        case department
        case position
        case companyName = "company_name"
        case startDate = "start_date"
        case deactivatedAt = "deactivated_at"
    }
}

extension User {
    static func == (lhs: User, rhs: User) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}