import Foundation
import UniformTypeIdentifiers

/// The supported file types for the Viewfinder.
public enum ProjectFileType {
    case image
    case document
    case model3D
    case unknown
}

/// A lightweight model that represents a project asset to be previewed in the Viewfinder.
public struct ProjectFile: Identifiable, Hashable {
    public let id = UUID()
    public let url: URL
    public let type: ProjectFileType
    public let fileName: String
    public let createdDate: Date?
    public let fileSize: Int64?

    public init(url: URL) {
        self.url = url
        self.fileName = url.lastPathComponent
        self.createdDate = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        if let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
            self.fileSize = Int64(size)
        } else {
            self.fileSize = nil
        }
        self.type = ProjectFile.determineType(from: url)
    }

    /// Attempts to infer the file type from the file extension or the Uniform Type Identifier when available.
    private static func determineType(from url: URL) -> ProjectFileType {
        let ext = url.pathExtension.lowercased()

        // 1. Fast path – rely on extension when trustworthy
        if ["png", "jpg", "jpeg", "heic", "gif", "tiff", "bmp"].contains(ext) {
            return .image
        } else if ext == "pdf" {
            return .document
        } else if ["usdz", "scn", "dae", "obj"].contains(ext) {
            return .model3D
        }

        // 2. Heuristic: inspect magic bytes for common formats (handles mis-labelled files)
        if let fh = try? FileHandle(forReadingFrom: url) {
            let headerData = try? fh.read(upToCount: 4)
            fh.closeFile()
            if let bytes = headerData {
                // %PDF
                if bytes.starts(with: [0x25, 0x50, 0x44, 0x46]) {
                    return .document
                }
                // PNG 89 50 4E 47
                if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
                    return .image
                }
                // JPEG FF D8 FF
                if bytes.starts(with: [0xFF, 0xD8, 0xFF]) {
                    return .image
                }
            }
        }

        // 3. Fallback to Uniform Type if available
        if let type = UTType(filenameExtension: ext) {
            if type.conforms(to: .image) { return .image }
            if type.conforms(to: .pdf) { return .document }
            if type.conforms(to: .sceneKitScene) || type.conforms(to: .usdz) { return .model3D }
        }
        return .unknown
    }
}
