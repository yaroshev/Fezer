import Foundation

struct UserEmergencyContact: Codable, Hashable, Equatable {
    var name: String
    var phone: String
}

struct User: Codable, Identifiable, Hashable {
    let id: UUID
    let email: String
    let firstName: String?
    let lastName: String?
    let role: UserRole
    let phoneNumber: String?
    let emergencyContacts: [UserEmergencyContact]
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
        emergencyContacts: [UserEmergencyContact] = [],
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
        self.emergencyContacts = emergencyContacts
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
        return "\(SupabaseService.shared.supabaseURL.absoluteString)/storage/v1/object/public/avatars/\(avatarUrl)"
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
        case emergencyContacts = "emergency_contacts"
        case avatarUrl = "avatar_url"
        case dateOfBirth = "date_of_birth"
        case bio
        case department
        case position
        case companyName = "company_name"
        case startDate = "start_date"
        case deactivatedAt = "deactivated_at"
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        email = try c.decode(String.self, forKey: .email)
        firstName = try c.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try c.decodeIfPresent(String.self, forKey: .lastName)
        role = try c.decodeIfPresent(UserRole.self, forKey: .role) ?? .user
        phoneNumber = try c.decodeIfPresent(String.self, forKey: .phoneNumber)
        emergencyContacts = (try c.decodeIfPresent([UserEmergencyContact].self, forKey: .emergencyContacts)) ?? []
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl)
        dateOfBirth = try c.decodeIfPresent(Date.self, forKey: .dateOfBirth)
        bio = try c.decodeIfPresent(String.self, forKey: .bio)
        department = try c.decodeIfPresent(String.self, forKey: .department)
        position = try c.decodeIfPresent(String.self, forKey: .position)
        companyName = try c.decodeIfPresent(String.self, forKey: .companyName)
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate)
        deactivatedAt = try c.decodeIfPresent(Date.self, forKey: .deactivatedAt)
    }
    
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(email, forKey: .email)
        try c.encodeIfPresent(firstName, forKey: .firstName)
        try c.encodeIfPresent(lastName, forKey: .lastName)
        try c.encode(role, forKey: .role)
        try c.encodeIfPresent(phoneNumber, forKey: .phoneNumber)
        try c.encode(emergencyContacts, forKey: .emergencyContacts)
        try c.encodeIfPresent(avatarUrl, forKey: .avatarUrl)
        try c.encodeIfPresent(dateOfBirth, forKey: .dateOfBirth)
        try c.encodeIfPresent(bio, forKey: .bio)
        try c.encodeIfPresent(department, forKey: .department)
        try c.encodeIfPresent(position, forKey: .position)
        try c.encodeIfPresent(companyName, forKey: .companyName)
        try c.encodeIfPresent(startDate, forKey: .startDate)
        try c.encodeIfPresent(deactivatedAt, forKey: .deactivatedAt)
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