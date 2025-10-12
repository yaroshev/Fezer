import Foundation
import Supabase

// MARK: - Access Request Management Service
class AccessRequestManagementService: ObservableObject {
    static let shared = AccessRequestManagementService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    // Note: For auth operations (signUp), we might need service role access
    // Current implementation uses regular client which may have limitations
    
    private init() {}
    
    // MARK: - Fetch Access Requests
    
    /// Fetch all pending access requests
    func fetchPendingAccessRequests() async throws -> [AccessRequest] {
        print("AccessRequestManagementService: Fetching pending access requests")
        
        let response = try await supabase
            .from("access_requests")
            .select("*")
            .eq("status", value: "pending")
            .order("created_at", ascending: false)
            .execute()
        
        guard let requestRecords = try? JSONDecoder().decode([AccessRequestResponse].self, from: response.data) else {
            print("AccessRequestManagementService: Failed to decode access requests")
            return []
        }
        
        let requests = requestRecords.compactMap { $0.toAccessRequest() }
        print("AccessRequestManagementService: Successfully fetched \(requests.count) pending requests")
        return requests
    }
    
    /// Fetch all access requests (including processed ones)
    func fetchAllAccessRequests() async throws -> [AccessRequest] {
        print("AccessRequestManagementService: Fetching all access requests")
        
        let response = try await supabase
            .from("access_requests")
            .select("*")
            .order("created_at", ascending: false)
            .execute()
        
        guard let requestRecords = try? JSONDecoder().decode([AccessRequestResponse].self, from: response.data) else {
            print("AccessRequestManagementService: Failed to decode access requests")
            return []
        }
        
        let requests = requestRecords.compactMap { $0.toAccessRequest() }
        print("AccessRequestManagementService: Successfully fetched \(requests.count) total requests")
        return requests
    }
    
    /// Get count of pending requests
    func getPendingRequestCount() async throws -> Int {
        print("AccessRequestManagementService: Getting pending request count")
        
        let response = try await supabase
            .from("access_requests")
            .select("id", head: true, count: .exact)
            .eq("status", value: "pending")
            .execute()
        
        let count = response.count ?? 0
        print("AccessRequestManagementService: Found \(count) pending requests")
        return count
    }
    
    // MARK: - Approve/Deny Requests
    
    /// Approve an access request and create user account
    func approveAccessRequest(
        _ request: AccessRequest,
        assignedRole: User.UserRole,
        adminNotes: String? = nil,
        reviewedBy: UUID,
        adminUser: User
    ) async throws -> User {
        print("AccessRequestManagementService: Approving request \(request.id)")
        
        // First, create the user account
        let newUser = try await createUserFromRequest(request, role: assignedRole, reviewedBy: reviewedBy, adminUser: adminUser)
        
        // Then update the access request status
        try await updateAccessRequestStatus(
            requestId: request.id,
            status: "approved",
            adminNotes: adminNotes,
            reviewedBy: reviewedBy
        )
        
        print("AccessRequestManagementService: Successfully approved request and created user")
        return newUser
    }
    
    /// Deny an access request
    func denyAccessRequest(
        _ request: AccessRequest,
        adminNotes: String? = nil,
        reviewedBy: UUID,
        adminUser: User
    ) async throws {
        print("AccessRequestManagementService: Denying request \(request.id)")
        
        try await updateAccessRequestStatus(
            requestId: request.id,
            status: "denied",
            adminNotes: adminNotes,
            reviewedBy: reviewedBy
        )
        
        // Send denial email notification
        do {
            try await EmailService.shared.sendDenialEmail(
                to: request,
                deniedBy: adminUser,
                reason: adminNotes
            )
            print("AccessRequestManagementService: ✅ Denial email sent successfully")
        } catch {
            print("AccessRequestManagementService: ⚠️ Failed to send denial email: \(error)")
            // Don't fail the entire denial process if email fails
        }
        
        print("AccessRequestManagementService: Successfully denied request")
    }
    
    // MARK: - Private Helper Methods
    
    private func createUserFromRequest(_ request: AccessRequest, role: User.UserRole, reviewedBy: UUID, adminUser: User) async throws -> User {
        print("AccessRequestManagementService: Creating user from request")
        
        // First, check if user already exists in our users table
        print("AccessRequestManagementService: Checking if user already exists with email: \(request.email)")
        
        do {
            let existingUserQuery = supabase
                .from("users")
                .select("id, email, first_name, last_name, role")
                .eq("email", value: request.email)
                .single()
            
            let existingUserResponse = try await existingUserQuery.execute()
            
            // If we get here, user already exists
            if let existingUserData = try? JSONDecoder().decode(UserResponseWithNames.self, from: existingUserResponse.data) {
                print("AccessRequestManagementService: User already exists with ID: \(existingUserData.id)")
                
                // Return the existing user (maybe update their role if needed)
                let existingUser = User(
                    id: UUID(uuidString: existingUserData.id) ?? UUID(),
                    email: existingUserData.email,
                    firstName: existingUserData.first_name ?? request.firstName,
                    lastName: existingUserData.last_name ?? request.lastName,
                    role: User.UserRole(rawValue: existingUserData.role) ?? role
                )
                
                print("AccessRequestManagementService: Returning existing user instead of creating duplicate")
                return existingUser
            }
        } catch {
            // User doesn't exist, continue with creation
            print("AccessRequestManagementService: User doesn't exist, proceeding with creation")
        }
        
        // Generate a temporary password for the initial signup (user will set their own)
        let temporaryPassword = generateTemporaryPassword()
        print("AccessRequestManagementService: Generated temporary password for initial signup")
        
        do {
            // Step 1: Create Supabase Auth user with email confirmation
            print("AccessRequestManagementService: Creating Supabase Auth user with email confirmation")
            
            // Use signUp with email confirmation - this will send our custom welcome email template
            let authResponse = try await supabase.auth.signUp(
                email: request.email,
                password: temporaryPassword
            )
            
            let userId = authResponse.user.id
            
            print("AccessRequestManagementService: Created Supabase Auth user with ID: \(userId)")
            print("AccessRequestManagementService: Email confirmation sent to: \(request.email)")
            
            // Step 2: Create custom user record with the same ID (in pending state)
            print("AccessRequestManagementService: Creating custom user record")
            let now = ISO8601DateFormatter().string(from: Date())
            let userInsert = UserInsert(
                id: userId,
                firstName: request.firstName,
                lastName: request.lastName,
                email: request.email,
                role: role.rawValue,
                createdAt: now,
                updatedAt: now
            )
            
            let _ = try await supabase
                .from("users")
                .insert(userInsert)
                .execute()
            
            let newUser = User(
                id: userId,
                email: request.email,
                firstName: request.firstName,
                lastName: request.lastName,
                role: role
            )
            
            print("AccessRequestManagementService: Successfully created user account")
            print("AccessRequestManagementService: ✅ User created and email confirmation sent")
            print("AccessRequestManagementService: User will need to confirm email and set password")
            
            return newUser
            
        } catch {
            print("AccessRequestManagementService: Error creating user: \(error)")
            
            // Provide more specific error handling
            if error.localizedDescription.contains("auth") {
                throw AccessRequestManagementError.userCreationFailed("Failed to create authentication account. Admin may need elevated permissions.")
            } else if error.localizedDescription.contains("duplicate key") {
                throw AccessRequestManagementError.userCreationFailed("User with this email already exists.")
            } else {
                throw AccessRequestManagementError.userCreationFailed(error.localizedDescription)
            }
        }
    }
    
    private func updateAccessRequestStatus(
        requestId: UUID,
        status: String,
        adminNotes: String?,
        reviewedBy: UUID
    ) async throws {
        print("AccessRequestManagementService: Updating request status to \(status)")
        
        let updateData = AccessRequestStatusUpdate(
            status: status,
            reviewed_at: ISO8601DateFormatter().string(from: Date()),
            reviewed_by: reviewedBy.uuidString,
            admin_notes: adminNotes
        )
        
        let _ = try await supabase
            .from("access_requests")
            .update(updateData)
            .eq("id", value: requestId.uuidString)
            .execute()
        
        print("AccessRequestManagementService: Successfully updated request status")
    }
    
    // MARK: - Helper Methods
    
    private func generateTemporaryPassword() -> String {
        // Generate a secure 12-character temporary password
        let characters = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*"
        return String((0..<12).map{ _ in characters.randomElement()! })
    }
}

// MARK: - Models

struct AccessRequest: Identifiable {
    let id: UUID
    let firstName: String
    let lastName: String
    let email: String
    let phoneNumber: String?
    let requestedRole: String
    let message: String?
    let status: String
    let createdAt: Date
    let reviewedAt: Date?
    let reviewedBy: UUID?
    let adminNotes: String?
    
    var displayName: String {
        "\(firstName) \(lastName)"
    }
    
    var formattedCreatedAt: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
}

struct AccessRequestResponse: Codable {
    let id: String
    let first_name: String
    let last_name: String
    let email: String
    let phone_number: String?
    let requested_role: String
    let message: String?
    let status: String
    let created_at: String
    let reviewed_at: String?
    let reviewed_by: String?
    let admin_notes: String?
    
    func toAccessRequest() -> AccessRequest? {
        guard let id = UUID(uuidString: self.id),
              let createdAt = ISO8601DateFormatter().date(from: created_at) else {
            return nil
        }
        
        let reviewedAtDate = reviewed_at != nil ? ISO8601DateFormatter().date(from: reviewed_at!) : nil
        let reviewedByUUID = reviewed_by != nil ? UUID(uuidString: reviewed_by!) : nil
        
        return AccessRequest(
            id: id,
            firstName: first_name,
            lastName: last_name,
            email: email,
            phoneNumber: phone_number,
            requestedRole: requested_role,
            message: message,
            status: status,
            createdAt: createdAt,
            reviewedAt: reviewedAtDate,
            reviewedBy: reviewedByUUID,
            adminNotes: admin_notes
        )
    }
}

struct AccessRequestStatusUpdate: Codable {
    let status: String
    let reviewed_at: String
    let reviewed_by: String
    let admin_notes: String?
}



// MARK: - Errors

enum AccessRequestManagementError: LocalizedError {
    case fetchFailed(String)
    case approveFailed(String)
    case denyFailed(String)
    case userCreationFailed(String)
    case invalidData
    
    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch access requests: \(message)"
        case .approveFailed(let message):
            return "Failed to approve request: \(message)"
        case .denyFailed(let message):
            return "Failed to deny request: \(message)"
        case .userCreationFailed(let message):
            return "Failed to create user: \(message)"
        case .invalidData:
            return "Invalid request data"
        }
    }
} 
