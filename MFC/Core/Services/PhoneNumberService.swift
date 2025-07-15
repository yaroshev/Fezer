import Foundation
import Supabase

// MARK: - PhoneNumber Service
class PhoneNumberService: ObservableObject {
    static let shared = PhoneNumberService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Get Phone Number
    
    /// Get phone number for a user from api.users table
    func getUserPhoneNumber(userId: UUID) async throws -> PhoneNumber? {
        print("PhoneNumberService: Fetching phone number for user: \(userId)")
        
        let response = try await supabase.database
            .schema("api")
            .from("users")
            .select("id, phone_number")
            .eq("id", value: userId.uuidString)
            .single()
            .execute()
        
        guard let userData = try? JSONDecoder().decode(UserPhoneResponse.self, from: response.data) else {
            print("PhoneNumberService: Failed to decode user phone data")
            throw PhoneNumberError.decodingFailed
        }
        
        guard let phoneNumberString = userData.phone_number, !phoneNumberString.isEmpty else {
            print("PhoneNumberService: No phone number found for user")
            return nil
        }
        
        let phoneNumber = PhoneNumber(
            id: UUID(), // Generate a temporary ID for UI purposes
            userId: userId,
            phoneNumber: phoneNumberString,
            phoneType: .mobile, // Default to mobile
            isPrimary: true // Since there's only one phone number, it's always primary
        )
        
        print("PhoneNumberService: Successfully fetched phone number")
        return phoneNumber
    }
    
    /// Fetch all phone numbers for a user (returns array for compatibility)
    func fetchUserPhoneNumbers(userId: UUID) async throws -> [PhoneNumber] {
        if let phoneNumber = try await getUserPhoneNumber(userId: userId) {
            return [phoneNumber]
        }
        return []
    }
    
    /// Get primary phone number for a user
    func getPrimaryPhoneNumber(userId: UUID) async throws -> PhoneNumber? {
        return try await getUserPhoneNumber(userId: userId)
    }
    
    // MARK: - Add/Update Phone Number
    
    /// Add or update phone number for a user
    func addPhoneNumber(
        userId: UUID,
        phoneNumber: String,
        phoneType: PhoneType,
        isPrimary: Bool = true
    ) async throws -> PhoneNumber {
        print("PhoneNumberService: Adding/updating phone number for user: \(userId)")
        
        let updateData = PhoneNumberUpdateRequest(phone_number: phoneNumber)
        
        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        print("PhoneNumberService: Successfully added/updated phone number")
        
        return PhoneNumber(
            id: UUID(),
            userId: userId,
            phoneNumber: phoneNumber,
            phoneType: phoneType,
            isPrimary: true
        )
    }
    
    // MARK: - Update Phone Number
    
    /// Update an existing phone number
    func updatePhoneNumber(
        phoneNumberId: UUID,
        phoneNumber: String? = nil,
        phoneType: PhoneType? = nil,
        isPrimary: Bool? = nil
    ) async throws {
        // For simplified version, we need the userId to update
        // This method is for compatibility with existing UI
        print("PhoneNumberService: updatePhoneNumber called - use updateUserPhoneNumber instead")
    }
    
    /// Update phone number for a specific user
    func updateUserPhoneNumber(userId: UUID, phoneNumber: String) async throws {
        print("PhoneNumberService: Updating phone number for user: \(userId)")
        
        let updateData = PhoneNumberUpdateRequest(phone_number: phoneNumber)
        
        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        print("PhoneNumberService: Successfully updated phone number")
    }
    
    /// Set a phone number as primary (no-op since there's only one)
    func setPrimaryPhoneNumber(phoneNumberId: UUID) async throws {
        print("PhoneNumberService: setPrimaryPhoneNumber called - no action needed (single phone number)")
    }
    
    // MARK: - Delete Phone Number
    
    /// Delete a phone number (clears the phone_number field)
    func deletePhoneNumber(phoneNumberId: UUID) async throws {
        print("PhoneNumberService: deletePhoneNumber called - use deleteUserPhoneNumber instead")
    }
    
    /// Delete phone number for a specific user
    func deleteUserPhoneNumber(userId: UUID) async throws {
        print("PhoneNumberService: Deleting phone number for user: \(userId)")
        
        let updateData = PhoneNumberUpdateRequest(phone_number: nil)
        
        let _ = try await supabase.database
            .schema("api")
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        print("PhoneNumberService: Successfully deleted phone number")
    }
    
    // MARK: - Validation
    
    /// Validate phone number format (basic validation)
    func validatePhoneNumber(_ phoneNumber: String) -> Bool {
        let phoneRegex = #"^\+?[\d\s\-\(\)]{10,15}$"#
        let phoneTest = NSPredicate(format: "SELF MATCHES %@", phoneRegex)
        return phoneTest.evaluate(with: phoneNumber)
    }
    
    /// Format phone number for display
    func formatPhoneNumber(_ phoneNumber: String) -> String {
        let digitsOnly = phoneNumber.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        
        if digitsOnly.count == 10 {
            let areaCode = String(digitsOnly.prefix(3))
            let exchange = String(digitsOnly.dropFirst(3).prefix(3))
            let number = String(digitsOnly.suffix(4))
            return "(\(areaCode)) \(exchange)-\(number)"
        } else if digitsOnly.count == 11 && digitsOnly.hasPrefix("1") {
            let areaCode = String(digitsOnly.dropFirst().prefix(3))
            let exchange = String(digitsOnly.dropFirst(4).prefix(3))
            let number = String(digitsOnly.suffix(4))
            return "+1 (\(areaCode)) \(exchange)-\(number)"
        }
        
        return phoneNumber
    }
}

// MARK: - Data Models

struct UserPhoneResponse: Codable {
    let id: String
    let phone_number: String?
}

struct PhoneNumberUpdateRequest: Codable {
    let phone_number: String?
}

// MARK: - Errors

enum PhoneNumberError: LocalizedError {
    case decodingFailed
    case validationFailed
    case primaryConflict
    case notFound
    case updateFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .decodingFailed:
            return "Failed to decode phone number data"
        case .validationFailed:
            return "Phone number format is invalid"
        case .primaryConflict:
            return "Cannot have multiple primary phone numbers"
        case .notFound:
            return "Phone number not found"
        case .updateFailed(let message):
            return "Failed to update phone number: \(message)"
        }
    }
} 