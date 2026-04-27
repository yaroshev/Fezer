import Foundation
import UIKit
import Supabase

// MARK: - Profile Service
final class ProfileService {
    static let shared = ProfileService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Fetch Profile
    
    /// Fetch complete user profile by ID
    func fetchUserProfile(userId: UUID) async throws -> User {
        debugLog("ProfileService: Fetching complete profile for user: \(userId)")
        
        do {
            // Fetch all user data from unified users table
            let userResponse = try await supabase
                .schema("api")
                .from("users")
                .select("id, email, first_name, last_name, role, phone_number, emergency_contacts, avatar_url, date_of_birth, bio, department, position, company_name, start_date")
                .eq("id", value: userId.uuidString)
                .single()
                .execute()
            
            // Check if task was cancelled before processing response
            guard !Task.isCancelled else {
                throw CancellationError()
            }
            
            guard let userData = try? JSONDecoder().decode(CompleteUserResponse.self, from: userResponse.data) else {
                debugLog("ProfileService: Failed to decode user data")
                throw ProfileError.decodingFailed
            }
            
            let user = User(
                id: UUID(uuidString: userData.id) ?? userId,
                email: userData.email,
                firstName: userData.first_name,
                lastName: userData.last_name,
                role: User.UserRole(rawValue: userData.role) ?? .user,
                phoneNumber: userData.phone_number,
                emergencyContacts: userData.emergency_contacts ?? [],
                avatarUrl: userData.avatar_url,
                dateOfBirth: parseDate(userData.date_of_birth),
                bio: userData.bio,
                department: userData.department,
                position: userData.position,
                companyName: userData.company_name,
                startDate: parseDate(userData.start_date)
            )
            
            debugLog("ProfileService: Successfully fetched profile for: \(user.displayName)")
            return user
        } catch {
            // Re-throw cancellation errors as-is
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                debugLog("ProfileService: Profile fetch was cancelled")
                throw error
            }
            
            debugLog("ProfileService: Error fetching profile: \(error)")
            throw error
        }
    }

    /// Sums point values from `api.points_events` for a user, when the table is readable. Returns `nil` if the query fails (e.g. schema mismatch or RLS).
    func fetchUserPointsTotal(userId: UUID) async -> Int? {
        do {
            let response = try await supabase
                .schema("api")
                .from("points_events")
                .select()
                .eq("user_id", value: userId.uuidString)
                .execute()
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
                return 0
            }
            var sum = 0
            for row in arr {
                if let p = row["points"] as? Int {
                    sum += p
                } else if let p = row["points"] as? Double {
                    sum += Int(p)
                } else if let p = row["amount"] as? Int {
                    sum += p
                } else if let p = row["amount"] as? Double {
                    sum += Int(p)
                } else if let p = row["score"] as? Int {
                    sum += p
                } else if let p = row["score"] as? Double {
                    sum += Int(p)
                }
            }
            return sum
        } catch {
            debugLog("ProfileService: fetchUserPointsTotal failed: \(error)")
            return nil
        }
    }
    
    // MARK: - Update Profile
    
    /// Update user profile information. Only the profile owner can update.
    func updateProfile(
        userId: UUID,
        firstName: String?,
        lastName: String?,
        phoneNumber: String?,
        emergencyContacts: [UserEmergencyContact],
        dateOfBirth: Date?,
        bio: String?,
        department: String?,
        position: String?,
        companyName: String?,
        startDate: Date?
    ) async throws {
        guard await MainActor.run(body: { AuthManager.shared.currentUser?.id == userId }) else {
            throw ProfileError.updateFailed
        }
        debugLog("ProfileService: Updating profile for user: \(userId)")
        
        // Update all fields in the users table
        let updateData = CompleteUserUpdateRequest(
            first_name: firstName,
            last_name: lastName,
            phone_number: phoneNumber,
            emergency_contacts: emergencyContacts,
            date_of_birth: formatDate(dateOfBirth),
            bio: bio,
            department: department,
            position: position,
            company_name: companyName,
            start_date: formatDate(startDate),
            updated_at: ISO8601DateFormatter().string(from: Date())
        )
        
        let _ = try await supabase
            .schema("api")
            .from("users")
            .update(updateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        debugLog("ProfileService: Successfully updated profile")
    }
    
    // MARK: - Avatar Upload
    
    /// Upload user avatar image. Only the profile owner can update.
    func uploadAvatar(userId: UUID, image: UIImage) async throws -> String {
        guard await MainActor.run(body: { AuthManager.shared.currentUser?.id == userId }) else {
            throw ProfileError.updateFailed
        }
        debugLog("ProfileService: Starting avatar upload for user: \(userId)")
        
        // Convert image to JPEG data
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw ProfileError.imageProcessingFailed
        }
        
        // Create file path: userId/avatar.jpg
        let fileName = "avatar.jpg"
        let filePath = "\(userId.uuidString)/\(fileName)"
        
        debugLog("ProfileService: Uploading image to path: \(filePath)")
        
        // Upload to Supabase Storage
        let _ = try await supabase.storage
            .from("avatars")
            .upload(filePath, data: imageData, options: FileOptions(
                cacheControl: StorageCacheControl.revalidatedHourly,
                upsert: true
            ))
        
        debugLog("ProfileService: Image uploaded successfully")
        
        // Update user's avatar_url in users table
        let avatarUpdateData = AvatarUpdateRequest(avatar_url: filePath)
        
        let _ = try await supabase
            .schema("api")
            .from("users")
            .update(avatarUpdateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        debugLog("ProfileService: Avatar URL updated in database")
        
        return filePath
    }
    
    /// Delete user avatar. Only the profile owner can delete.
    func deleteAvatar(userId: UUID) async throws {
        guard await MainActor.run(body: { AuthManager.shared.currentUser?.id == userId }) else {
            throw ProfileError.updateFailed
        }
        debugLog("ProfileService: Deleting avatar for user: \(userId)")
        
        let filePath = "\(userId.uuidString)/avatar.jpg"
        
        // Delete from storage
        let _ = try await supabase.storage
            .from("avatars")
            .remove(paths: [filePath])
        
        // Clear avatar_url in users table
        let avatarUpdateData = AvatarUpdateRequest(avatar_url: nil)
        
        let _ = try await supabase
            .schema("api")
            .from("users")
            .update(avatarUpdateData)
            .eq("id", value: userId.uuidString)
            .execute()
        
        debugLog("ProfileService: Avatar deleted successfully")
    }
    
    // MARK: - Helper Methods
    
    private func parseDate(_ dateString: String?) -> Date? {
        guard let dateString = dateString else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: dateString)
    }
    
    private func formatDate(_ date: Date?) -> String? {
        guard let date = date else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

// MARK: - Database Response Models

struct CompleteUserResponse: Codable {
    let id: String
    let email: String
    let first_name: String?
    let last_name: String?
    let role: String
    let phone_number: String?
    let emergency_contacts: [UserEmergencyContact]?
    let avatar_url: String?
    let date_of_birth: String?
    let bio: String?
    let department: String?
    let position: String?
    let company_name: String?
    let start_date: String?
}

// MARK: - Update Request Models

struct CompleteUserUpdateRequest: Codable {
    let first_name: String?
    let last_name: String?
    let phone_number: String?
    let emergency_contacts: [UserEmergencyContact]
    let date_of_birth: String?
    let bio: String?
    let department: String?
    let position: String?
    let company_name: String?
    let start_date: String?
    let updated_at: String
}

struct AvatarUpdateRequest: Codable {
    let avatar_url: String?
}

// MARK: - Errors

enum ProfileError: Error {
    case decodingFailed
    case imageProcessingFailed
    case uploadFailed
    case updateFailed
    
    var localizedDescription: String {
        switch self {
        case .decodingFailed:
            return "Failed to decode profile data"
        case .imageProcessingFailed:
            return "Failed to process image"
        case .uploadFailed:
            return "Failed to upload file"
        case .updateFailed:
            return "Failed to update profile"
        }
    }
} 
