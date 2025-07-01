import Foundation
import Supabase
import UIKit
import UniformTypeIdentifiers

// MARK: - Credentials Service
class CredentialsService: ObservableObject {
    static let shared = CredentialsService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Fetch Credentials
    
    /// Fetch all credentials for a user
    func fetchUserCredentials(userId: UUID) async throws -> [Credential] {
        print("CredentialsService: Fetching credentials for user: \(userId)")
        
        let response = try await supabase
            .from("user_credentials")
            .select("*")
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .execute()
        
        guard let credentialData = try? JSONDecoder().decode([CredentialResponse].self, from: response.data) else {
            print("CredentialsService: Failed to decode credentials")
            throw CredentialsError.decodingFailed
        }
        
        let credentials = credentialData.compactMap { $0.toCredential() }
        print("CredentialsService: Successfully fetched \(credentials.count) credentials")
        return credentials
    }
    
    /// Get credentials expiring soon
    func getExpiringCredentials(userId: UUID, withinDays: Int = 30) async throws -> [Credential] {
        let credentials = try await fetchUserCredentials(userId: userId)
        let thirtyDaysFromNow = Calendar.current.date(byAdding: .day, value: withinDays, to: Date()) ?? Date()
        
        return credentials.filter { credential in
            guard let expiryDate = credential.expiryDate else { return false }
            return expiryDate <= thirtyDaysFromNow && expiryDate >= Date()
        }
    }
    
    /// Get expired credentials
    func getExpiredCredentials(userId: UUID) async throws -> [Credential] {
        let credentials = try await fetchUserCredentials(userId: userId)
        return credentials.filter { $0.isExpired }
    }
    
    // MARK: - Add Credential
    
    /// Upload a new credential document
    func uploadCredential(
        userId: UUID,
        title: String,
        description: String? = nil,
        fileData: Data,
        fileName: String,
        fileType: String,
        issueDate: Date? = nil,
        expiryDate: Date? = nil,
        issuingOrganization: String? = nil
    ) async throws -> Credential {
        print("CredentialsService: Uploading credential for user: \(userId)")
        
        // Validate file type
        guard isValidFileType(fileType) else {
            throw CredentialsError.invalidFileType
        }
        
        // Validate file size (max 10MB)
        guard fileData.count <= 10 * 1024 * 1024 else {
            throw CredentialsError.fileTooLarge
        }
        
        // Create unique file path
        let fileExtension = getFileExtension(from: fileName)
        let uniqueFileName = "\(UUID().uuidString).\(fileExtension)"
        let filePath = "\(userId.uuidString)/\(uniqueFileName)"
        
        print("CredentialsService: Uploading file to path: \(filePath)")
        
        // Upload to Supabase Storage
        let _ = try await supabase.storage
            .from("credentials")
            .upload(path: filePath, file: fileData, options: FileOptions(upsert: false))
        
        print("CredentialsService: File uploaded successfully")
        
        // Create credential record
        let credential = Credential(
            userId: userId,
            title: title,
            description: description,
            filePath: filePath,
            fileName: fileName,
            fileType: fileType,
            fileSize: fileData.count,
            issueDate: issueDate,
            expiryDate: expiryDate,
            issuingOrganization: issuingOrganization
        )
        
        let insertData = CredentialInsert(from: credential)
        
        let _ = try await supabase
            .from("user_credentials")
            .insert(insertData)
            .execute()
        
        print("CredentialsService: Successfully added credential record")
        return credential
    }
    
    // MARK: - Update Credential
    
    /// Update credential information (not the file)
    func updateCredential(
        credentialId: UUID,
        title: String? = nil,
        description: String? = nil,
        issueDate: Date? = nil,
        expiryDate: Date? = nil,
        issuingOrganization: String? = nil
    ) async throws {
        print("CredentialsService: Updating credential: \(credentialId)")
        
        let updateData = CredentialUpdate(
            title: title,
            description: description,
            issueDate: issueDate,
            expiryDate: expiryDate,
            issuingOrganization: issuingOrganization
        )
        
        let _ = try await supabase
            .from("user_credentials")
            .update(updateData)
            .eq("id", value: credentialId.uuidString)
            .execute()
        
        print("CredentialsService: Successfully updated credential")
    }
    
    // MARK: - Delete Credential
    
    /// Delete a credential and its associated file
    func deleteCredential(credentialId: UUID) async throws {
        print("CredentialsService: Deleting credential: \(credentialId)")
        
        // First get the credential to find the file path
        let credential = try await fetchCredentialById(credentialId)
        
        // Delete the file from storage
        let _ = try await supabase.storage
            .from("credentials")
            .remove(paths: [credential.filePath])
        
        print("CredentialsService: File deleted from storage")
        
        // Delete the database record
        let _ = try await supabase
            .from("user_credentials")
            .delete()
            .eq("id", value: credentialId.uuidString)
            .execute()
        
        print("CredentialsService: Successfully deleted credential")
    }
    
    // MARK: - File Operations
    
    /// Get download URL for a credential file
    func getCredentialFileURL(filePath: String) async throws -> URL {
        let signedURL = try await supabase.storage
            .from("credentials")
            .createSignedURL(path: filePath, expiresIn: 3600) // 1 hour expiry
        
        return signedURL
    }
    
    /// Download credential file data
    func downloadCredentialFile(filePath: String) async throws -> Data {
        let fileData = try await supabase.storage
            .from("credentials")
            .download(path: filePath)
        
        return fileData
    }
    
    // MARK: - Helper Methods
    
    private func fetchCredentialById(_ id: UUID) async throws -> Credential {
        let response = try await supabase
            .from("user_credentials")
            .select("*")
            .eq("id", value: id.uuidString)
            .single()
            .execute()
        
        guard let credentialData = try? JSONDecoder().decode(CredentialResponse.self, from: response.data),
              let credential = credentialData.toCredential() else {
            throw CredentialsError.decodingFailed
        }
        
        return credential
    }
    
    private func isValidFileType(_ fileType: String) -> Bool {
        let allowedTypes = [
            "pdf", "jpg", "jpeg", "png", "gif", "tiff", "bmp",
            "doc", "docx", "xls", "xlsx", "ppt", "pptx"
        ]
        return allowedTypes.contains(fileType.lowercased())
    }
    
    private func getFileExtension(from fileName: String) -> String {
        return String(fileName.split(separator: ".").last ?? "pdf")
    }
    
    // MARK: - Validation
    
    /// Validate credential title
    func validateCredentialTitle(_ title: String) -> Bool {
        return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    /// Get file type from file extension
    func getFileType(from fileName: String) -> String {
        return getFileExtension(from: fileName).lowercased()
    }
    
    /// Get MIME type from file extension
    func getMimeType(from fileExtension: String) -> String {
        switch fileExtension.lowercased() {
        case "pdf":
            return "application/pdf"
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "gif":
            return "image/gif"
        case "tiff":
            return "image/tiff"
        case "bmp":
            return "image/bmp"
        case "doc":
            return "application/msword"
        case "docx":
            return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xls":
            return "application/vnd.ms-excel"
        case "xlsx":
            return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case "ppt":
            return "application/vnd.ms-powerpoint"
        case "pptx":
            return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        default:
            return "application/octet-stream"
        }
    }
}

// MARK: - Errors

enum CredentialsError: LocalizedError {
    case decodingFailed
    case invalidFileType
    case fileTooLarge
    case uploadFailed(String)
    case downloadFailed(String)
    case invalidURL
    case notFound
    case updateFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .decodingFailed:
            return "Failed to decode credential data"
        case .invalidFileType:
            return "Invalid file type. Please upload PDF, image, or document files only."
        case .fileTooLarge:
            return "File size too large. Maximum size is 10MB."
        case .uploadFailed(let message):
            return "Failed to upload file: \(message)"
        case .downloadFailed(let message):
            return "Failed to download file: \(message)"
        case .invalidURL:
            return "Invalid file URL"
        case .notFound:
            return "Credential not found"
        case .updateFailed(let message):
            return "Failed to update credential: \(message)"
        }
    }
} 