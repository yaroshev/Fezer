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
    
    // Custom encoding to ensure UUIDs are lowercase
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(projectId.uuidString.lowercased(), forKey: .projectId)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encode(filePath, forKey: .filePath)
        try container.encode(fileName, forKey: .fileName)
        try container.encode(fileSize, forKey: .fileSize)
        try container.encode(fileType, forKey: .fileType)
        try container.encode(uploadedBy.uuidString.lowercased(), forKey: .uploadedBy)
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
        ["image/jpeg", "image/jpg", "image/png", "image/webp", "image/gif", "image/x-adobe-dng"].contains(fileType.lowercased())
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
    case dng = "image/x-adobe-dng"
    
    var displayName: String {
        switch self {
        case .pdf: return "PDF"
        case .jpeg, .jpg: return "JPEG"
        case .png: return "PNG"
        case .webp: return "WebP"
        case .dng: return "DNG"
        }
    }
    
    var fileExtensions: [String] {
        switch self {
        case .pdf: return ["pdf"]
        case .jpeg: return ["jpeg", "jpg"]
        case .jpg: return ["jpg", "jpeg"]
        case .png: return ["png"]
        case .webp: return ["webp"]
        case .dng: return ["dng"]
        }
    }
}

// MARK: - Blueprint Model (extends ProjectDrawing for blueprint-specific functionality)
struct Blueprint: Identifiable, Codable, Hashable {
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
    let updatedAt: Date?
    let isActive: Bool
    
    // Blueprint-specific properties
    var floorLevel: String?
    var scaleFactor: Double?
    var coordinateBounds: CoordinateBounds?
    
    init(from projectDrawing: ProjectDrawing) {
        self.id = projectDrawing.id
        self.projectId = projectDrawing.projectId
        self.name = projectDrawing.name
        self.description = projectDrawing.description
        self.filePath = projectDrawing.filePath
        self.fileName = projectDrawing.fileName
        self.fileSize = projectDrawing.fileSize
        self.fileType = projectDrawing.fileType
        self.uploadedBy = projectDrawing.uploadedBy
        self.createdAt = projectDrawing.createdAt
        self.updatedAt = projectDrawing.updatedAt
        self.isActive = projectDrawing.isActive
        
        // Parse blueprint-specific data from description or metadata
        self.floorLevel = nil // Will be enhanced later
        self.scaleFactor = 1.0
        self.coordinateBounds = nil
    }
}

// MARK: - Coordinate System
struct CoordinateBounds: Codable, Hashable {
    let minX: Double
    let maxX: Double
    let minY: Double
    let maxY: Double
    
    var width: Double { maxX - minX }
    var height: Double { maxY - minY }
}

struct BlueprintCoordinate: Codable, Hashable {
    let x: Double
    let y: Double
    
    // Convert from screen coordinates to PDF coordinates
    static func fromScreen(_ screenPoint: CGPoint, bounds: CoordinateBounds, screenSize: CGSize) -> BlueprintCoordinate {
        let xRatio = screenPoint.x / screenSize.width
        let yRatio = screenPoint.y / screenSize.height
        
        let pdfX = bounds.minX + (xRatio * bounds.width)
        let pdfY = bounds.minY + (yRatio * bounds.height)
        
        return BlueprintCoordinate(x: pdfX, y: pdfY)
    }
    
    // Convert from PDF coordinates to screen coordinates
    func toScreen(bounds: CoordinateBounds, screenSize: CGSize) -> CGPoint {
        let xRatio = (x - bounds.minX) / bounds.width
        let yRatio = (y - bounds.minY) / bounds.height
        
        let screenX = xRatio * screenSize.width
        let screenY = yRatio * screenSize.height
        
        return CGPoint(x: screenX, y: screenY)
    }
}

// MARK: - Blueprint State
enum BlueprintState: Equatable {
    case empty
    case loading
    case loaded([Blueprint])
    case error(String)
}

extension BlueprintState: CustomStringConvertible {
    var description: String {
        switch self {
        case .empty:
            return "empty"
        case .loading:
            return "loading"
        case .loaded(let blueprints):
            return "loaded(\(blueprints.count) blueprints)"
        case .error(let message):
            return "error(\(message))"
        }
    }
}

// MARK: - Extensions
extension Blueprint {
    var isDisplayable: Bool {
        return fileType.lowercased() == "pdf" || 
               fileType.lowercased().contains("image")
    }
    
    var isPDF: Bool {
        fileType.lowercased() == "application/pdf" || fileName.lowercased().hasSuffix(".pdf")
    }
    
    var isImage: Bool {
        ["image/jpeg", "image/jpg", "image/png", "image/webp", "image/gif", "image/x-adobe-dng"].contains(fileType.lowercased())
    }
    
    var displayName: String {
        return name.isEmpty ? fileName : name
    }
    
    var formattedFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSize)
    }
    
    var fileExtension: String {
        (fileName as NSString).pathExtension.uppercased()
    }
} 