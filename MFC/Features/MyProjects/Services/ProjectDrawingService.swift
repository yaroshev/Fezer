import Foundation
import Supabase
import UIKit

// MARK: - Project Drawing Service

class ProjectDrawingService {
    static let shared = ProjectDrawingService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let tableName = "api.project_drawings"
    private let bucketName = "project-drawings"
    
    private init() {}
    
    // MARK: - File Upload
    
    func uploadDrawing(
        projectId: UUID,
        name: String,
        description: String?,
        fileData: Data,
        fileName: String,
        fileType: String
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
            uploadedBy: userId
        )
        
        let response = try await supabase
            .from(tableName)
            .insert(drawingInsert)
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder()
        let insertedDrawing = try decoder.decode(ProjectDrawing.self, from: response.data)
        
        return insertedDrawing
    }
    
    // MARK: - Fetch Drawings
    
    func fetchDrawings(for projectId: UUID) async throws -> [ProjectDrawing] {
        let response = try await supabase
            .from(tableName)
            .select()
            .eq("project_id", value: projectId.uuidString)
            .eq("is_active", value: true)
            .order("created_at", ascending: false)
            .execute()
            
        let decoder = JSONDecoder()
        let drawings = try decoder.decode([ProjectDrawing].self, from: response.data)
        
        return drawings
    }
    
    func fetchDrawingsWithUploader(for projectId: UUID) async throws -> [ProjectDrawingWithUploader] {
        let response = try await supabase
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
            .eq("project_id", value: projectId.uuidString)
            .eq("is_active", value: true)
            .order("created_at", ascending: false)
            .execute()
            
        let decoder = JSONDecoder()
        let drawings = try decoder.decode([ProjectDrawingWithUploader].self, from: response.data)
        
        return drawings
    }
    
    // MARK: - Get Drawing Details
    
    func fetchDrawing(id: UUID) async throws -> ProjectDrawing? {
        do {
            let response = try await supabase
                .from(tableName)
                .select()
                .eq("id", value: id.uuidString)
                .eq("is_active", value: true)
                .single()
                .execute()
                
            let decoder = JSONDecoder()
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
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder()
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
            .eq("id", value: id.uuidString)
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
            return (false, "Unsupported file type. Please use PDF, JPEG, PNG, or WebP files")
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
        default:
            return nil
        }
    }
} 
