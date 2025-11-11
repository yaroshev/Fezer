import Foundation
import Supabase

// Lightweight user service used across UI flows
// Provides just the APIs referenced by views/viewmodels
@MainActor
final class UserManagementService: ObservableObject {
    static let shared = UserManagementService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private init() {}
    
    // MARK: - Queries
    func fetchAllUsers() async throws -> [User] {
        let response = try await supabase.database
            .schema("api")
            .from("users")
            .select("id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position")
            .order("first_name", ascending: true)
            .order("last_name", ascending: true)
            .execute()
        
        if let rows = try? JSONDecoder().decode([UserResponseWithNames].self, from: response.data) {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            return rows.map { row in
                let dob: Date? = row.date_of_birth.flatMap { formatter.date(from: $0) }
                return User(
                    id: UUID(uuidString: row.id) ?? UUID(),
                    email: row.email,
                    firstName: row.first_name,
                    lastName: row.last_name,
                    role: User.UserRole(rawValue: row.role) ?? .user,
                    phoneNumber: row.phone_number,
                    avatarUrl: row.avatar_url,
                    dateOfBirth: dob,
                    bio: row.bio,
                    department: row.department,
                    position: row.position
                )
            }
        }
        
        // Fallback to empty list if decoding fails
        return []
    }
    
    // Minimal create used by TeamDetailView inline user creation
    func createUser(email: String, firstName: String, lastName: String, role: User.UserRole) async throws -> User {
        let now = ISO8601DateFormatter().string(from: Date())
        let id = UUID()
        let insert = UserInsert(
            id: id,
            firstName: firstName,
            lastName: lastName,
            email: email,
            role: role.rawValue,
            createdAt: now,
            updatedAt: now
        )
        
        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .insert(insert)
            .execute()
        
        return User(
            id: id,
            email: email,
            firstName: firstName,
            lastName: lastName,
            role: role
        )
    }

    // MARK: - Updates

    func updateUserCompany(userId: UUID, companyName: String?) async throws {
        let update = UserCompanyUpdateRequest(
            company_name: companyName,
            updated_at: ISO8601DateFormatter().string(from: Date())
        )

        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .update(update)
            .eq("id", value: userId.uuidString)
            .execute()
    }

    func updateUserRole(userId: UUID, role: User.UserRole) async throws {
        struct RoleUpdate: Codable { let role: String; let updated_at: String }
        let update = RoleUpdate(role: role.rawValue, updated_at: ISO8601DateFormatter().string(from: Date()))
        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .update(update)
            .eq("id", value: userId.uuidString)
            .execute()
    }
}

// MARK: - Update Models
struct UserCompanyUpdateRequest: Codable {
    let company_name: String?
    let updated_at: String
}


