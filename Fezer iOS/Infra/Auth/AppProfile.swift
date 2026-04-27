import Foundation

// MARK: - Profile Type

enum ProfileType: String, Codable, CaseIterable {
    case user
    case company

    var icon: String {
        switch self {
        case .user: return "person.fill"
        case .company: return "building.2.fill"
        }
    }
}

// MARK: - App Profile (enum for type-safe storage)

enum AppProfile: Identifiable, Hashable {
    case user(UserProfile)
    case company(CompanyProfile)

    var id: UUID {
        switch self {
        case .user(let p): return p.id
        case .company(let p): return p.id
        }
    }

    var displayName: String {
        switch self {
        case .user(let p): return p.displayName
        case .company(let p): return p.displayName
        }
    }

    var imageUrl: String? {
        switch self {
        case .user(let p): return p.imageUrl
        case .company(let p): return p.imageUrl
        }
    }

    var profileType: ProfileType {
        switch self {
        case .user: return .user
        case .company: return .company
        }
    }
}

// MARK: - User Profile

struct UserProfile: Hashable {
    let user: User

    var id: UUID { user.id }
    var displayName: String { user.displayName }
    var imageUrl: String? { user.fullAvatarUrl }
}

// MARK: - Company Profile

struct CompanyProfile: Hashable {
    let company: Company

    var id: UUID { company.id }
    var displayName: String { company.name }
    var imageUrl: String? { company.imageUrl }
}
