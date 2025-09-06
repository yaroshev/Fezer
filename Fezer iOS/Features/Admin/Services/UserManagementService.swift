import Foundation
import Supabase

// MARK: - User Management Service
class UserManagementService: ObservableObject {
    static let shared = UserManagementService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let userSchema = "api"
    
    private init() {}
    
    // MARK: - Fetch Users
    
    /// Fetch all users (for admin view)
    func fetchAllUsers() async throws -> [User] {
        print("UserManagementService: Fetching all users")
        
        let response = try await supabase.database
            .schema(userSchema)
            .from("users")
            .select("id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position")
            .order("created_at", ascending: false)
            .execute()
        
        guard let userRecords = try? JSONDecoder().decode([UserResponseWithNames].self, from: response.data) else {
            print("UserManagementService: Failed to decode users")
            return []
        }
        
        let users = userRecords.compactMap { record -> User? in
            guard let id = UUID(uuidString: record.id) else { return nil }
            
            // Parse date of birth
            var dateOfBirth: Date?
            if let dobString = record.date_of_birth {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                dateOfBirth = formatter.date(from: dobString)
            }
            
            return User(
                id: id,
                email: record.email,
                firstName: record.first_name,
                lastName: record.last_name,
                role: User.UserRole(rawValue: record.role) ?? .employee,
                phoneNumber: record.phone_number,
                avatarUrl: record.avatar_url,
                dateOfBirth: dateOfBirth,
                bio: record.bio,
                department: record.department,
                position: record.position
            )
        }
        
        print("UserManagementService: Successfully fetched \(users.count) users")
        return users
    }
    
    /// Search users by name or email
    func searchUsers(query: String) async throws -> [User] {
        print("UserManagementService: Searching users with query: \(query)")
        
        let response = try await supabase.database
            .schema(userSchema)
            .from("users")
            .select("id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position")
            .or("email.ilike.%\(query)%,first_name.ilike.%\(query)%,last_name.ilike.%\(query)%")
            .order("created_at", ascending: false)
            .execute()
        
        guard let userRecords = try? JSONDecoder().decode([UserResponseWithNames].self, from: response.data) else {
            print("UserManagementService: Failed to decode search results")
            return []
        }
        
        let users = userRecords.compactMap { record -> User? in
            guard let id = UUID(uuidString: record.id) else { return nil }
            
            // Parse date of birth
            var dateOfBirth: Date?
            if let dobString = record.date_of_birth {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                dateOfBirth = formatter.date(from: dobString)
            }
            
            return User(
                id: id,
                email: record.email,
                firstName: record.first_name,
                lastName: record.last_name,
                role: User.UserRole(rawValue: record.role) ?? .employee,
                phoneNumber: record.phone_number,
                avatarUrl: record.avatar_url,
                dateOfBirth: dateOfBirth,
                bio: record.bio,
                department: record.department,
                position: record.position
            )
        }
        
        print("UserManagementService: Found \(users.count) users matching query")
        return users
    }
    
    // MARK: - Update User
    
    /// Update user role
    func updateUserRole(userId: UUID, newRole: User.UserRole) async throws {
        print("UserManagementService: Updating user \(userId) role to \(newRole.rawValue)")
        
        let updateData = UserRoleUpdate(role: newRole.rawValue)
        
        let _ = try await supabase.database
            .schema(userSchema)
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        print("UserManagementService: Successfully updated user role")
    }
    
    /// Update user profile
    func updateUserProfile(userId: UUID, firstName: String?, lastName: String?) async throws {
        print("UserManagementService: Updating user \(userId) profile")
        
        let updateData = UserProfileUpdate(
            first_name: firstName,
            last_name: lastName
        )
        
        let _ = try await supabase.database
            .schema(userSchema)
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        print("UserManagementService: Successfully updated user profile")
    }
    
    // MARK: - Create User
    
    /// Create a new user (for admin manual creation)
    func createUser(email: String, firstName: String, lastName: String, role: User.UserRole) async throws -> User {
        print("UserManagementService: Creating new user with email: \(email)")
        
        // Generate a temporary password for the new user
        let temporaryPassword = generateTemporaryPassword()
        print("UserManagementService: Generated temporary password for user")
        
        do {
            // Step 1: Create Supabase Auth user
            print("UserManagementService: Creating Supabase Auth user")
            let authResponse = try await supabase.auth.signUp(
                email: email,
                password: temporaryPassword
            )
            
            let userId = authResponse.user.id
            print("UserManagementService: Created Supabase Auth user with ID: \(userId)")
            
            // Step 2: Create custom user record with the same ID
            print("UserManagementService: Creating custom user record")
            let now = ISO8601DateFormatter().string(from: Date())
            let userInsert = UserInsert(
                id: userId,
                firstName: firstName,
                lastName: lastName,
                email: email,
                role: role.rawValue,
                createdAt: now,
                updatedAt: now
            )
            
            let _ = try await supabase.database
                .schema(userSchema)
                .from("users")
                .insert(userInsert)
                .execute()
            
            let newUser = User(
                id: userId,
                email: email,
                firstName: firstName,
                lastName: lastName,
                role: role
            )
            
            print("UserManagementService: Successfully created complete user account")
            
            // Send welcome email with temporary password
            print("UserManagementService: Temporary password for \(email): \(temporaryPassword)")
            print("UserManagementService: Sending welcome email...")
            
            // Note: When creating users directly (not from requests), we use a generic admin user
            // In a real implementation, you might want to pass the actual admin user
            let adminUser = User(
                id: UUID(),
                email: "admin@mfc.com",
                firstName: "System",
                lastName: "Administrator",
                role: .admin
            )
            
            do {
                try await EmailService.shared.sendWelcomeEmail(
                    to: newUser,
                    temporaryPassword: temporaryPassword,
                    approvedBy: adminUser
                )
                print("UserManagementService: ✅ Welcome email sent successfully")
            } catch {
                print("UserManagementService: ⚠️ Failed to send welcome email: \(error)")
                // Don't fail the entire user creation process if email fails
            }
            
            return newUser
            
        } catch {
            print("UserManagementService: Error creating user: \(error)")
            
            // Provide more specific error handling
            if error.localizedDescription.contains("auth") {
                throw UserManagementError.updateFailed("Failed to create authentication account. Admin may need elevated permissions.")
            } else {
                throw UserManagementError.updateFailed("Failed to create user: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func generateTemporaryPassword() -> String {
        // Generate a secure 12-character temporary password
        let characters = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*"
        return String((0..<12).map{ _ in characters.randomElement()! })
    }
    
    // MARK: - User Statistics
    
    /// Get user count by role (lightweight - just counts)
    func getUserStats() async throws -> UserStats {
        print("UserManagementService: Fetching user statistics (lightweight)")
        
        // Use count queries instead of fetching all data
        async let totalCount = getTotalUserCount()
        async let adminCount = getUserCountByRole("admin")
        async let employeeCount = getUserCountByRole("employee") 
        async let clientCount = getUserCountByRole("client")
        
        let stats = UserStats(
            totalUsers: try await totalCount,
            adminCount: try await adminCount,
            employeeCount: try await employeeCount,
            clientCount: try await clientCount
        )
        
        print("UserManagementService: Stats - Total: \(stats.totalUsers), Admin: \(stats.adminCount), Employee: \(stats.employeeCount), Client: \(stats.clientCount)")
        return stats
    }
    
    private func getTotalUserCount() async throws -> Int {
        let response = try await supabase.database
            .schema(userSchema)
            .from("users")
            .select("id", head: true, count: .exact)
            .execute()
        return response.count ?? 0
    }
    
    private func getUserCountByRole(_ role: String) async throws -> Int {
        let response = try await supabase.database
            .schema(userSchema)
            .from("users")
            .select("id", head: true, count: .exact)
            .eq("role", value: role)
            .execute()
        return response.count ?? 0
    }
}

// MARK: - Database Models

struct UserRoleUpdate: Codable {
    let role: String
}

struct UserProfileUpdate: Codable {
    let first_name: String?
    let last_name: String?
}



struct UserRoleRecord: Codable {
    let role: String
}

// MARK: - User Stats Model

struct UserStats {
    let totalUsers: Int
    let adminCount: Int
    let employeeCount: Int
    let clientCount: Int
}

// MARK: - Errors

enum UserManagementError: LocalizedError {
    case fetchFailed(String)
    case updateFailed(String)
    case invalidData
    
    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch users: \(message)"
        case .updateFailed(let message):
            return "Failed to update user: \(message)"
        case .invalidData:
            return "Invalid user data"
        }
    }
} 