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
    let phaseId: UUID?
    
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
        case phaseId = "phase_id"
    }
}

extension ProjectDrawing {
    /// V2 bridge: `api.object` with `type = drawing`, `meta.project_id`, blueprint files only (no `location_id`).
    init?(obj: Obj) {
        guard obj.isDrawing,
              obj.locationId == nil,
              let projectId = obj.projectId,
              let filePath = obj.filePath,
              let fileName = obj.fileName,
              let fileType = obj.fileType,
              let uploadedBy = obj.createdBy
        else { return nil }

        self.id = obj.id
        self.projectId = projectId
        self.name = obj.name
        self.description = obj.taskDescription
        self.filePath = filePath
        self.fileName = fileName
        self.fileSize = Int64(obj.fileSize ?? 0)
        self.fileType = fileType
        self.uploadedBy = uploadedBy
        self.createdAt = obj.createdAt
        self.updatedAt = obj.updatedAt
        self.isActive = obj.status != V2ObjectStatus.archived.rawValue
        self.phaseId = obj.phaseId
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
    let phaseId: UUID?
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
        case phaseId = "phase_id"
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
    let phaseId: UUID?
    
    enum CodingKeys: String, CodingKey {
        case projectId = "project_id"
        case name
        case description
        case filePath = "file_path"
        case fileName = "file_name"
        case fileSize = "file_size"
        case fileType = "file_type"
        case uploadedBy = "uploaded_by"
        case phaseId = "phase_id"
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
        try container.encodeIfPresent(phaseId?.uuidString.lowercased(), forKey: .phaseId)
    }
}

// MARK: - Drawing Update Models

struct ProjectDrawingUpdate: Codable {
    let name: String?
    let description: String?
    let phaseId: UUID?
    
    enum CodingKeys: String, CodingKey {
        case name
        case description
        case phaseId = "phase_id"
    }
    
    init(name: String? = nil, description: String? = nil, phaseId: UUID? = nil) {
        self.name = name
        self.description = description
        self.phaseId = phaseId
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
    let phaseId: UUID?
    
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
        self.phaseId = projectDrawing.phaseId
        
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

// MARK: - Project Coordinate System
/// Unified coordinate system for all layers in a project
struct ProjectCoordinateSystem: Codable, Hashable {
    let projectId: UUID
    let bounds: CoordinateBounds
    let baseScale: Double // Scale factor for the reference layer
    let referenceLayerId: UUID? // The layer used as coordinate reference
    
    init(projectId: UUID, bounds: CoordinateBounds, baseScale: Double = 1.0, referenceLayerId: UUID? = nil) {
        self.projectId = projectId
        self.bounds = bounds
        self.baseScale = baseScale
        self.referenceLayerId = referenceLayerId
    }
    
    /// Convert from project coordinates to normalized coordinates (0-1 range)
    func projectToNormalized(_ point: CGPoint) -> CGPoint {
        let xNorm = (point.x - bounds.minX) / bounds.width
        let yNorm = (point.y - bounds.minY) / bounds.height
        return CGPoint(x: xNorm, y: yNorm)
    }
    
    /// Convert from normalized coordinates to project coordinates
    func normalizedToProject(_ point: CGPoint) -> CGPoint {
        let x = bounds.minX + (point.x * bounds.width)
        let y = bounds.minY + (point.y * bounds.height)
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Layer Mapping
/// Defines how a layer maps to the project coordinate system
struct LayerMapping: Codable, Hashable {
    let layerId: UUID
    let transform: LayerTransform
    let bounds: CoordinateBounds
    let scale: Double
    let rotation: Double // In radians
    let offset: CGPoint
    
    init(layerId: UUID, bounds: CoordinateBounds, scale: Double = 1.0, rotation: Double = 0, offset: CGPoint = .zero) {
        self.layerId = layerId
        self.bounds = bounds
        self.scale = scale
        self.rotation = rotation
        self.offset = offset
        self.transform = LayerTransform(scale: scale, rotation: rotation, offset: offset)
    }
    
    /// Convert from layer coordinates to project coordinates
    func layerToProject(_ point: CGPoint) -> CGPoint {
        return transform.apply(to: point)
    }
    
    /// Convert from project coordinates to layer coordinates
    func projectToLayer(_ point: CGPoint) -> CGPoint {
        return transform.inverse().apply(to: point)
    }
    
    /// Convert from layer coordinates to document coordinates (0-1 range)
    func layerToDocument(_ point: CGPoint) -> CGPoint {
        let xNorm = (point.x - bounds.minX) / bounds.width
        let yNorm = (point.y - bounds.minY) / bounds.height
        return CGPoint(x: xNorm, y: yNorm)
    }
    
    /// Convert from document coordinates to layer coordinates
    func documentToLayer(_ point: CGPoint) -> CGPoint {
        let x = bounds.minX + (point.x * bounds.width)
        let y = bounds.minY + (point.y * bounds.height)
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Layer Transform
/// Encapsulates coordinate transformation between layers
struct LayerTransform: Codable, Hashable {
    let scale: Double
    let rotation: Double
    let offset: CGPoint
    
    private var cachedTransform: CGAffineTransform?
    private var cachedInverse: CGAffineTransform?
    
    init(scale: Double, rotation: Double, offset: CGPoint) {
        self.scale = scale
        self.rotation = rotation
        self.offset = offset
    }
    
    /// Get the CGAffineTransform representation
    var affineTransform: CGAffineTransform {
        if let cached = cachedTransform {
            return cached
        }
        
        let transform = CGAffineTransform.identity
            .scaledBy(x: scale, y: scale)
            .rotated(by: rotation)
            .translatedBy(x: offset.x, y: offset.y)
        
        // Note: We can't cache this in a struct due to mutability
        return transform
    }
    
    /// Apply transform to a point
    func apply(to point: CGPoint) -> CGPoint {
        return point.applying(affineTransform)
    }
    
    /// Get inverse transform
    func inverse() -> LayerTransform {
        return LayerTransform(
            scale: 1.0 / scale,
            rotation: -rotation,
            offset: CGPoint(x: -offset.x, y: -offset.y)
        )
    }
}

// MARK: - Viewport State
/// Preserves viewport state across layer switches
struct ViewportState: Codable, Hashable {
    let centerPoint: CGPoint // In project coordinates
    let zoomLevel: Double
    let layerId: UUID
    let timestamp: Date
    
    init(centerPoint: CGPoint, zoomLevel: Double, layerId: UUID, timestamp: Date = Date()) {
        self.centerPoint = centerPoint
        self.zoomLevel = zoomLevel
        self.layerId = layerId
        self.timestamp = timestamp
    }
    
    /// Convert viewport to layer-specific coordinates
    func toLayerViewport(using mapping: LayerMapping) -> LayerViewportState {
        let layerCenter = mapping.projectToLayer(centerPoint)
        let layerDocumentCenter = mapping.layerToDocument(layerCenter)
        
        return LayerViewportState(
            documentCenter: layerDocumentCenter,
            zoomLevel: zoomLevel * mapping.scale,
            bounds: mapping.bounds
        )
    }
}

// MARK: - Layer Viewport State
/// Viewport state specific to a layer's document coordinate system
struct LayerViewportState: Codable, Hashable {
    let documentCenter: CGPoint // In document coordinates (0-1)
    let zoomLevel: Double
    let bounds: CoordinateBounds
    
    /// Convert to screen coordinates for display
    func toScreenViewport(containerSize: CGSize) -> ScreenViewportState {
        let screenCenter = CGPoint(
            x: documentCenter.x * containerSize.width,
            y: documentCenter.y * containerSize.height
        )
        
        return ScreenViewportState(
            center: screenCenter,
            zoomLevel: zoomLevel,
            containerSize: containerSize
        )
    }
}

// MARK: - Screen Viewport State
/// Viewport state in screen coordinates
struct ScreenViewportState {
    let center: CGPoint
    let zoomLevel: Double
    let containerSize: CGSize
}

// MARK: - Task Pin Data
/// Represents a task pin with its positioning data
struct TaskPin: Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let projectCoordinate: CGPoint
    let task: ProjectTask
    let isSelected: Bool
    let clustered: Bool
    let clusterCount: Int
    
    init(task: ProjectTask, projectCoordinate: CGPoint, isSelected: Bool = false, clustered: Bool = false, clusterCount: Int = 1) {
        self.id = task.id
        self.taskId = task.id
        self.projectCoordinate = projectCoordinate
        self.task = task
        self.isSelected = isSelected
        self.clustered = clustered
        self.clusterCount = clusterCount
    }
    
    /// Convert to layer coordinates for display
    func toLayerCoordinate(using mapping: LayerMapping) -> CGPoint {
        return mapping.projectToLayer(projectCoordinate)
    }
    
    /// Convert to document coordinates for display
    func toDocumentCoordinate(using mapping: LayerMapping) -> CGPoint {
        let layerCoord = toLayerCoordinate(using: mapping)
        return mapping.layerToDocument(layerCoord)
    }
}

// MARK: - Pin Cluster
/// Represents a cluster of pins at low zoom levels
struct PinCluster: Identifiable, Hashable {
    let id = UUID()
    let pins: [TaskPin]
    let centerCoordinate: CGPoint
    let radius: Double
    
    var count: Int { pins.count }
    
    init(pins: [TaskPin], centerCoordinate: CGPoint, radius: Double) {
        self.pins = pins
        self.centerCoordinate = centerCoordinate
        self.radius = radius
    }
    
    /// Priority for cluster display (high priority = urgent/overdue tasks)
    var priority: TaskPriority {
        let priorities = pins.map { $0.task.priority }
        if priorities.contains(.extreme) { return .extreme }
        if priorities.contains(.urgent) { return .urgent }
        if priorities.contains(.high) { return .high }
        if priorities.contains(.medium) { return .medium }
        return .low
    }
    
    /// Contains overdue tasks
    var hasOverdueTasks: Bool {
        pins.contains { $0.task.isOverdue }
    }
} 