import Foundation

struct UserInsert: Codable {
    let id: UUID
    let firstName: String
    let lastName: String
    let email: String
    let role: String
    let createdAt: String
    let updatedAt: String
    
    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName = "last_name"
        case email
        case role
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
} 