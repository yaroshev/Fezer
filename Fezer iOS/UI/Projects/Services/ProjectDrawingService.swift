import Foundation
import Supabase
import UIKit

// MARK: - Project Drawing Service (v2 `api.object` type `drawing`)

class ProjectDrawingService {
    static let shared = ProjectDrawingService()

    private let store = Store.shared
    private let client = SupabaseService.shared.supabaseClient

    private var drawingCacheDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Fezer/storage/project-blueprints", isDirectory: true)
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
        guard let project = try await store.object(id: projectId) else {
            throw NSError(domain: "ProjectDrawingService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Project not found"])
        }
        let orgId = project.orgId

        let obj = try await store.uploadProjectBlueprint(
            projectId: projectId,
            orgId: orgId,
            name: name,
            description: description,
            fileData: fileData,
            fileName: fileName,
            fileType: fileType,
            phaseId: phaseId,
            uploadedBy: userId
        )
        guard let drawing = ProjectDrawing(obj: obj) else {
            throw NSError(domain: "ProjectDrawingService", code: 500, userInfo: [NSLocalizedDescriptionKey: "Invalid drawing payload"])
        }
        return drawing
    }

    // MARK: - Fetch Drawings

    func fetchDrawings(for projectId: UUID, phaseId: UUID? = nil) async throws -> [ProjectDrawing] {
        let objs = try await store.projectBlueprintObjects(
            projectId: projectId,
            phaseId: phaseId,
            showUnassigned: false
        )
        return objs.compactMap { ProjectDrawing(obj: $0) }
    }

    func fetchDrawingsWithUploader(for projectId: UUID, phaseId: UUID? = nil) async throws -> [ProjectDrawingWithUploader] {
        let drawings = try await fetchDrawings(for: projectId, phaseId: phaseId)
        var out: [ProjectDrawingWithUploader] = []
        out.reserveCapacity(drawings.count)
        for d in drawings {
            let uploader = try await store.lookupUser(d.uploadedBy)
                ?? User(id: d.uploadedBy, email: "unknown@local", role: .user)
            out.append(ProjectDrawingWithUploader(
                id: d.id,
                projectId: d.projectId,
                name: d.name,
                description: d.description,
                filePath: d.filePath,
                fileName: d.fileName,
                fileSize: d.fileSize,
                fileType: d.fileType,
                uploadedBy: d.uploadedBy,
                createdAt: d.createdAt,
                updatedAt: d.updatedAt,
                isActive: d.isActive,
                phaseId: d.phaseId,
                uploader: uploader
            ))
        }
        return out
    }

    func fetchUnassignedDrawings(for projectId: UUID) async throws -> [ProjectDrawing] {
        let objs = try await store.projectBlueprintObjects(
            projectId: projectId,
            phaseId: nil,
            showUnassigned: true
        )
        return objs.compactMap { ProjectDrawing(obj: $0) }
    }

    // MARK: - Get Drawing Details

    func fetchDrawing(id: UUID) async throws -> ProjectDrawing? {
        guard let obj = try await store.object(id: id), let d = ProjectDrawing(obj: obj) else {
            return nil
        }
        guard d.isActive else { return nil }
        return d
    }

    // MARK: - Update Drawing (name / description)

    func updateDrawing(id: UUID, update: ProjectDrawingUpdate) async throws -> ProjectDrawing {
        let obj = try await store.updateProjectBlueprint(
            id: id,
            name: update.name,
            description: update.description,
            clearPhase: false
        )
        guard let d = ProjectDrawing(obj: obj) else {
            throw NSError(domain: "ProjectDrawingService", code: 500, userInfo: [NSLocalizedDescriptionKey: "Update failed"])
        }
        return d
    }

    /// Moves a blueprint between phases (including unassigned when `phaseId` is `nil`).
    func setBlueprintPhase(id: UUID, phaseId: UUID?) async throws -> ProjectDrawing {
        let obj: Obj
        if let phaseId {
            obj = try await store.updateProjectBlueprint(id: id, phaseId: phaseId, clearPhase: false)
        } else {
            obj = try await store.updateProjectBlueprint(id: id, clearPhase: true)
        }
        guard let d = ProjectDrawing(obj: obj) else {
            throw NSError(domain: "ProjectDrawingService", code: 500, userInfo: [NSLocalizedDescriptionKey: "Update failed"])
        }
        return d
    }

    // MARK: - Delete Drawing

    func deleteDrawing(id: UUID) async throws {
        try await store.deleteProjectBlueprint(id: id)
    }

    // MARK: - Get File URL

    func getFileURL(for drawing: ProjectDrawing) async -> URL? {
        do {
            let url = try client.storage
                .from("project-drawings")
                .getPublicURL(path: drawing.filePath)
            return url
        } catch {
            return nil
        }
    }

    func getSignedURL(for drawing: ProjectDrawing, expiresIn: TimeInterval = 3600) async throws -> URL {
        let url = try await client.storage
            .from("project-drawings")
            .createSignedURL(path: drawing.filePath, expiresIn: Int(expiresIn))
        return url
    }

    // MARK: - Download File

    func downloadFile(for drawing: ProjectDrawing) async throws -> Data {
        try FileManager.default.createDirectory(at: drawingCacheDirectory, withIntermediateDirectories: true)
        let safeName = drawing.fileName.replacingOccurrences(of: "/", with: "_")
        let version = Int(drawing.updatedAt.timeIntervalSince1970)
        let local = drawingCacheDirectory.appendingPathComponent("\(drawing.id.uuidString)_\(version)_\(safeName)")
        if FileManager.default.fileExists(atPath: local.path) {
            return try Data(contentsOf: local)
        }
        let data = try await SupabaseStorageRemoteData.load(
            bucket: "project-drawings",
            path: drawing.filePath,
            supabase: client
        )
        try data.write(to: local, options: .atomic)
        return data
    }

    // MARK: - File Validation

    func validateFile(data: Data, fileName: String, fileType: String) -> (isValid: Bool, error: String?) {
        let maxFileSize: Int64 = 10 * 1024 * 1024
        if data.count > maxFileSize {
            return (false, "File size exceeds 10MB limit")
        }

        let supportedTypes = SupportedDrawingFileType.allCases.map { $0.rawValue }
        if !supportedTypes.contains(fileType.lowercased()) {
            return (false, "Unsupported file type. Please use PDF, JPEG, PNG, WebP, or DNG files")
        }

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

        let bytes = data.prefix(8)

        if bytes.starts(with: [0x25, 0x50, 0x44, 0x46]) {
            return "application/pdf"
        } else if bytes.starts(with: [0xFF, 0xD8, 0xFF]) {
            return "image/jpeg"
        } else if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            return "image/png"
        } else if bytes.starts(with: [0x52, 0x49, 0x46, 0x46]) && data.count > 11 {
            if data[8] == 0x57 && data[9] == 0x45 && data[10] == 0x42 && data[11] == 0x50 {
                return "image/webp"
            }
        }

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
