import Foundation
import Supabase

// MARK: - Access Request Service
class AccessRequestService: ObservableObject {
    static let shared = AccessRequestService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Submit Access Request
    
    /// Submit a new access request
    func submitAccessRequest(
        firstName: String,
        lastName: String,
        email: String,
        phoneNumber: String?,
        requestedRole: String,
        message: String?
    ) async throws {
        print("AccessRequestService: Submitting access request for \(email)")
        
        let accessRequestData = AccessRequestInsert(
            id: UUID().uuidString,
            first_name: firstName,
            last_name: lastName,
            email: email,
            phone_number: phoneNumber,
            requested_role: requestedRole,
            message: message,
            status: "pending",
            created_at: ISO8601DateFormatter().string(from: Date())
        )
        
        print("AccessRequestService: Inserting with data: \(accessRequestData)")
        
        let _ = try await supabase
            .from("access_requests")
            .insert(accessRequestData)
            .execute()
        
        print("AccessRequestService: Successfully submitted access request")
    }
    
    // MARK: - Test Database Connection
    
    /// Test if we can connect to the access_requests table
    func testDatabaseConnection() async throws {
        print("AccessRequestService: Testing database connection...")
        
        // Try a simple select to test connectivity and RLS policies
        let _ = try await supabase
            .from("access_requests")
            .select("id")
            .limit(1)
            .execute()
        
        print("AccessRequestService: Database connection test successful")
    }
}

// MARK: - Database Models

struct AccessRequestInsert: Codable {
    let id: String
    let first_name: String
    let last_name: String
    let email: String
    let phone_number: String?
    let requested_role: String
    let message: String?
    let status: String
    let created_at: String
}

// MARK: - Errors

enum AccessRequestError: LocalizedError {
    case submitFailed(String)
    case invalidData
    case databaseConnectionFailed
    
    var errorDescription: String? {
        switch self {
        case .submitFailed(let message):
            return message
        case .invalidData:
            return "Invalid request data"
        case .databaseConnectionFailed:
            return "Unable to connect to database"
        }
    }
} 