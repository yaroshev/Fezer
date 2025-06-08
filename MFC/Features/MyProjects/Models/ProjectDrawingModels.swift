import Foundation

// MARK: - Project Drawing Models

struct ProjectDrawing: Codable, Identifiable {
    let id: UUID
    let projectId: UUID
    let name: String
    let description: String?
    let filePath: String
    let fileName: String
    let fileSize: Int64
    let fileType: String
    let uploadedBy: UUID
    let createdAt: Date
    let updatedAt: Date
    let isActive: Bool
    
    enum CodingKeys: String, CodingKey {
        case id
        case projectId = "project_id"
        case name
        case description
        case filePath = "file_path"
        case fileName = "file_name"
        case fileSize = "file_size"
        case fileType = "file_type"
        case uploadedBy = "uploaded_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case isActive = "is_active"
    }
}

// MARK: - Drawing Response Models (for API responses with user details)

struct ProjectDrawingWithUploader: Codable, Identifiable {
    let id: UUID
    let projectId: UUID
    let name: String
    let description: String?
    let filePath: String
    let fileName: String
    let fileSize: Int64
    let fileType: String
    let uploadedBy: UUID
    let createdAt: Date
    let updatedAt: Date
    let isActive: Bool
    let uploader: User
    
    enum CodingKeys: String, CodingKey {
        case id
        case projectId = "project_id"
        case name
        case description
        case filePath = "file_path"
        case fileName = "file_name"
        case fileSize = "file_size"
        case fileType = "file_type"
        case uploadedBy = "uploaded_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case isActive = "is_active"
        case uploader
    }
}

// MARK: - Drawing Insert Models

struct ProjectDrawingInsert: Codable {
    let projectId: UUID
    let name: String
    let description: String?
    let filePath: String
    let fileName: String
    let fileSize: Int64
    let fileType: String
    let uploadedBy: UUID
    
    enum CodingKeys: String, CodingKey {
        case projectId = "project_id"
        case name
        case description
        case filePath = "file_path"
        case fileName = "file_name"
        case fileSize = "file_size"
        case fileType = "file_type"
        case uploadedBy = "uploaded_by"
    }
}

// MARK: - Drawing Update Models

struct ProjectDrawingUpdate: Codable {
    let name: String?
    let description: String?
    
    enum CodingKeys: String, CodingKey {
        case name
        case description
    }
}

// MARK: - Drawing Annotation Models (for future use)

struct DrawingAnnotation: Codable, Identifiable {
    let id: UUID
    let drawingId: UUID
    let annotationData: String // JSON string for coordinates, text, etc.
    let createdBy: UUID
    let createdAt: Date
    let updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case drawingId = "drawing_id"
        case annotationData = "annotation_data"
        case createdBy = "created_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
    
    // Helper methods for annotation data
    var parsedAnnotationData: [String: Any]? {
        guard let data = annotationData.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
    
    static func createAnnotationData(from dictionary: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: dictionary) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - Helper Extensions

extension ProjectDrawing {
    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
    
    var isImage: Bool {
        ["image/jpeg", "image/jpg", "image/png", "image/webp", "image/gif"].contains(fileType.lowercased())
    }
    
    var isPDF: Bool {
        fileType.lowercased() == "application/pdf" || fileName.lowercased().hasSuffix(".pdf")
    }
    
    var fileExtension: String {
        (fileName as NSString).pathExtension.uppercased()
    }
}

// MARK: - Supported File Types

enum SupportedDrawingFileType: String, CaseIterable {
    case pdf = "application/pdf"
    case jpeg = "image/jpeg"
    case jpg = "image/jpg"  
    case png = "image/png"
    case webp = "image/webp"
    
    var displayName: String {
        switch self {
        case .pdf: return "PDF"
        case .jpeg, .jpg: return "JPEG"
        case .png: return "PNG"
        case .webp: return "WebP"
        }
    }
    
    var fileExtensions: [String] {
        switch self {
        case .pdf: return ["pdf"]
        case .jpeg: return ["jpeg", "jpg"]
        case .jpg: return ["jpg", "jpeg"]
        case .png: return ["png"]
        case .webp: return ["webp"]
        }
    }
} 