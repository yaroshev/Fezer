import Foundation
import Supabase
import UIKit

// MARK: - Project Drawing Service

class ProjectDrawingService {
    static let shared = ProjectDrawingService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let tableName = "project_drawings"
    private let bucketName = "project-drawings"
    
    // Custom date formatter for PostgreSQL timestamps with microseconds in ISO8601 format
    private static let postgresDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSZZZZZ" // ISO8601 with 5-digit fractional seconds
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
    
    // Fallback formatter for standard 3-digit fractional seconds
    private static let iso8601WithMillisFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZZZZZ" // ISO8601 with 3-digit fractional seconds
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
    
    // Standard ISO8601 formatter (no fractional seconds)
    private static let iso8601Formatter = ISO8601DateFormatter()
    
    // Custom date decoding strategy
    private static let customDateDecodingStrategy: JSONDecoder.DateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let dateString = try container.decode(String.self)
        
        print("🐛 DEBUG: Attempting to decode date string: '\(dateString)'")
        
        // Try PostgreSQL format with 5-digit fractional seconds first
        if let date = postgresDateFormatter.date(from: dateString) {
            print("🐛 DEBUG: Successfully parsed with PostgreSQL formatter (5-digit)")
            return date
        }
        
        // Try ISO8601 with 3-digit fractional seconds
        if let date = iso8601WithMillisFormatter.date(from: dateString) {
            print("🐛 DEBUG: Successfully parsed with ISO8601 3-digit formatter")
            return date
        }
        
        // Fall back to standard ISO8601 (no fractional seconds)
        if let date = iso8601Formatter.date(from: dateString) {
            print("🐛 DEBUG: Successfully parsed with standard ISO8601 formatter")
            return date
        }
        
        print("🐛 DEBUG: Failed to parse date string with all formatters")
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date string \(dateString)")
    }
    
    private init() {}
    
    // MARK: - File Upload
    
    func uploadDrawing(
        projectId: UUID,
        name: String,
        description: String?,
        fileData: Data,
        fileName: String,
        fileType: String,
        phaseId: UUID? = nil
    ) async throws -> ProjectDrawing {
        guard let userId = await AuthManager.shared.currentUser?.id else {
            throw NSError(domain: "ProjectDrawingService", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }
        
        // Generate unique file path
        let fileExtension = (fileName as NSString).pathExtension
        let uniqueFileName = "\(UUID().uuidString).\(fileExtension)"
        let filePath = "\(projectId)/\(uniqueFileName)"
        
        // Upload file to Supabase Storage
        let _ = try await supabase.storage
            .from(bucketName)
            .upload(path: filePath, file: fileData, options: FileOptions(
                cacheControl: "3600",
                contentType: fileType
            ))
        
        // Create database record
        let drawingInsert = ProjectDrawingInsert(
            projectId: projectId,
            name: name,
            description: description,
            filePath: filePath,
            fileName: fileName,
            fileSize: Int64(fileData.count),
            fileType: fileType,
            uploadedBy: userId,
            phaseId: phaseId
        )
        
        let response = try await supabase
            .from(tableName)
            .insert(drawingInsert)
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        let insertedDrawing = try decoder.decode(ProjectDrawing.self, from: response.data)
        
        return insertedDrawing
    }
    
    // MARK: - Fetch Drawings
    
    func fetchDrawings(for projectId: UUID, phaseId: UUID? = nil) async throws -> [ProjectDrawing] {
        print("🐛 DEBUG: Fetching drawings for project_id: \(projectId.uuidString)")
        
        var query = supabase
            .from(tableName)
            .select()
            .eq("project_id", value: projectId.uuidString.lowercased())
            .eq("is_active", value: true)
            
        if let phaseId = phaseId {
            query = query.eq("phase_id", value: phaseId.uuidString.lowercased())
        }
        // Note: If phaseId is nil, we show all drawings regardless of phase assignment
            
        let response = try await query
            .order("created_at", ascending: false)
            .execute()
            
        // Debug: Print the raw JSON response
        if let jsonString = String(data: response.data, encoding: .utf8) {
            print("🐛 DEBUG: Raw JSON response from project_drawings:")
            print(jsonString)
            
            // Extract and show project_ids from the response
            if let jsonData = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                let returnedProjectIds = jsonData.compactMap { $0["project_id"] as? String }
                print("🐛 DEBUG: Project IDs in response: \(returnedProjectIds)")
                print("🐛 DEBUG: Requested project ID: \(projectId.uuidString)")
                // Fix case sensitivity issue by comparing lowercased UUIDs
                let requestedProjectIdLower = projectId.uuidString.lowercased()
                let matchFound = returnedProjectIds.contains { $0.lowercased() == requestedProjectIdLower }
                print("🐛 DEBUG: Filtering match: \(matchFound)")
            }
        }
            
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        
        do {
            let drawings = try decoder.decode([ProjectDrawing].self, from: response.data)
            print("🐛 DEBUG: Successfully decoded \(drawings.count) drawings")
            
            // Debug: Show project_id of each decoded drawing
            for drawing in drawings {
                print("🐛 DEBUG: Drawing '\(drawing.name)' belongs to project: \(drawing.projectId.uuidString)")
            }
            
            return drawings
        } catch {
            print("🐛 DEBUG: Decoding failed with error: \(error)")
            if let decodingError = error as? DecodingError {
                print("🐛 DEBUG: Decoding error details: \(decodingError)")
            }
            throw error
        }
    }
    
    func fetchDrawingsWithUploader(for projectId: UUID, phaseId: UUID? = nil) async throws -> [ProjectDrawingWithUploader] {
        var query = supabase
            .from(tableName)
            .select("""
                *,
                uploader:api.users!project_drawings_uploaded_by_fkey(
                    id,
                    first_name,
                    last_name,
                    email,
                    role
                )
            """)
            .eq("project_id", value: projectId.uuidString.lowercased())
            .eq("is_active", value: true)
            
        if let phaseId = phaseId {
            query = query.eq("phase_id", value: phaseId.uuidString.lowercased())
        }
        // Note: If phaseId is nil, we show all drawings regardless of phase assignment
            
        let response = try await query
            .order("created_at", ascending: false)
            .execute()
            
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        let drawings = try decoder.decode([ProjectDrawingWithUploader].self, from: response.data)
        
        return drawings
    }
    
    // MARK: - Fetch Unassigned Drawings (no phase)
    
    func fetchUnassignedDrawings(for projectId: UUID) async throws -> [ProjectDrawing] {
        let query = supabase
            .from(tableName)
            .select()
            .eq("project_id", value: projectId.uuidString.lowercased())
            .eq("is_active", value: true)
            .filter("phase_id", operator: "is", value: "null")
            
        let response = try await query
            .order("created_at", ascending: false)
            .execute()
            
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        
        let drawings = try decoder.decode([ProjectDrawing].self, from: response.data)
        return drawings
    }
    
    // MARK: - Get Drawing Details
    
    func fetchDrawing(id: UUID) async throws -> ProjectDrawing? {
        do {
            let response = try await supabase
                .from(tableName)
                .select()
                .eq("id", value: id.uuidString.lowercased())
                .eq("is_active", value: true)
                .single()
                .execute()
                
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
            let drawing = try decoder.decode(ProjectDrawing.self, from: response.data)
            return drawing
        } catch {
            return nil
        }
    }
    
    // MARK: - Update Drawing
    
    func updateDrawing(id: UUID, update: ProjectDrawingUpdate) async throws -> ProjectDrawing {
        let response = try await supabase
            .from(tableName)
            .update(update)
            .eq("id", value: id.uuidString.lowercased())
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        let updatedDrawing = try decoder.decode(ProjectDrawing.self, from: response.data)
        
        return updatedDrawing
    }
    
    // MARK: - Delete Drawing
    
    func deleteDrawing(id: UUID) async throws {
        // First get the drawing to obtain the file path
        let fetchedDrawing = try await fetchDrawing(id: id)
        guard let drawing = fetchedDrawing else {
            throw NSError(domain: "ProjectDrawingService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Drawing not found"])
        }
        
        // Delete file from storage
        try await supabase.storage
            .from(bucketName)
            .remove(paths: [drawing.filePath])
        
        // Soft delete from database (set is_active to false)
        let _ = try await supabase
            .from(tableName)
            .update(["is_active": false])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }
    
    // MARK: - Get File URL
    
    func getFileURL(for drawing: ProjectDrawing) async -> URL? {
        do {
            let url = try await supabase.storage
                .from(bucketName)
                .getPublicURL(path: drawing.filePath)
            return url
        } catch {
            print("Error getting file URL: \(error)")
            return nil
        }
    }
    
    func getSignedURL(for drawing: ProjectDrawing, expiresIn: TimeInterval = 3600) async throws -> URL {
        let url = try await supabase.storage
            .from(bucketName)
            .createSignedURL(path: drawing.filePath, expiresIn: Int(expiresIn))
        return url
    }
    
    // MARK: - Download File
    
    func downloadFile(for drawing: ProjectDrawing) async throws -> Data {
        let data = try await supabase.storage
            .from(bucketName)
            .download(path: drawing.filePath)
        
        return data
    }
    
    // MARK: - File Validation
    
    func validateFile(data: Data, fileName: String, fileType: String) -> (isValid: Bool, error: String?) {
        // Check file size (max 10MB for drawings)
        let maxFileSize: Int64 = 10 * 1024 * 1024 // 10MB
        if data.count > maxFileSize {
            return (false, "File size exceeds 10MB limit")
        }
        
        // Check file type
        let supportedTypes = SupportedDrawingFileType.allCases.map { $0.rawValue }
        if !supportedTypes.contains(fileType.lowercased()) {
            return (false, "Unsupported file type. Please use PDF, JPEG, PNG, WebP, or DNG files")
        }
        
        // Check file extension matches type
        let fileExtension = (fileName as NSString).pathExtension.lowercased()
        let expectedExtensions: [String]
        
        switch fileType.lowercased() {
        case "application/pdf":
            expectedExtensions = ["pdf"]
        case "image/jpeg", "image/jpg":
            expectedExtensions = ["jpg", "jpeg"]
        case "image/png":
            expectedExtensions = ["png"]
        case "image/webp":
            expectedExtensions = ["webp"]
        case "image/x-adobe-dng":
            expectedExtensions = ["dng"]
        default:
            return (false, "Unsupported file type")
        }
        
        if !expectedExtensions.contains(fileExtension) {
            return (false, "File extension doesn't match file type")
        }
        
        return (true, nil)
    }
    
    // MARK: - Helper Methods
    
    func generateFileName(originalName: String, projectId: UUID) -> String {
        let fileExtension = (originalName as NSString).pathExtension
        let baseName = (originalName as NSString).deletingPathExtension
        let cleanBaseName = baseName.replacingOccurrences(of: " ", with: "_")
        let timestamp = Int(Date().timeIntervalSince1970)
        
        return "\(cleanBaseName)_\(timestamp).\(fileExtension)"
    }
}

// MARK: - File Type Detection

extension ProjectDrawingService {
    func detectFileType(from data: Data, fileName: String) -> String? {
        let fileExtension = (fileName as NSString).pathExtension.lowercased()
        
        // Check magic bytes for common file types
        let bytes = data.prefix(8)
        
        if bytes.starts(with: [0x25, 0x50, 0x44, 0x46]) { // PDF magic bytes
            return "application/pdf"
        } else if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { // JPEG magic bytes
            return "image/jpeg"
        } else if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) { // PNG magic bytes
            return "image/png"
        } else if bytes.starts(with: [0x52, 0x49, 0x46, 0x46]) && data.count > 11 { // WebP magic bytes (RIFF)
            if data.count > 11 && data[8] == 0x57 && data[9] == 0x45 && data[10] == 0x42 && data[11] == 0x50 {
                return "image/webp"
            }
        }
        
        // Fallback to file extension
        switch fileExtension {
        case "pdf":
            return "application/pdf"
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "webp":
            return "image/webp"
        case "dng":
            return "image/x-adobe-dng"
        default:
            return nil
        }
    }
} 
