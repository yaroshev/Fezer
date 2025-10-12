import Foundation

/// Downloads and stores heavy blueprint files (PDFs, images, etc.) so that
/// they open instantly after the first load – even across app restarts.
actor ProjectAssetCache {
    // MARK: - Singleton
    static let shared = ProjectAssetCache()

    // MARK: - Initialisation
    private let fileManager = FileManager.default
    private let cacheDirectory: URL

    private init() {
        let base = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
        cacheDirectory = base.appendingPathComponent("project_files", isDirectory: true)
        if !fileManager.fileExists(atPath: cacheDirectory.path) {
            try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        }
    }

    // MARK: - Public API
    /// Returns a local file URL for the blueprint. Downloads it once if missing.
    /// - Parameters:
    ///   - blueprint: Blueprint describing the file.
    ///   - remoteURLProvider: Closure that provides a (possibly signed) remote URL.
    func localURL(for blueprint: Blueprint, remoteURLProvider: @escaping () async throws -> URL) async throws -> URL {
        let mod = Int((blueprint.updatedAt ?? blueprint.createdAt).timeIntervalSince1970)
        let ext = (blueprint.fileName as NSString).pathExtension
        let filename = "\(blueprint.id.uuidString)-\(mod).\(ext)"
        let fileURL = cacheDirectory.appendingPathComponent(filename)

        // Return immediately if we already have the file.
        if fileManager.fileExists(atPath: fileURL.path) {
            return fileURL
        }

        // Download and store.
        let remoteURL = try await remoteURLProvider()
        let (data, _) = try await URLSession.shared.data(from: remoteURL)
        try data.write(to: fileURL, options: .atomic)

        // Clean up old versions of this blueprint if any.
        cleanupOldVersions(for: blueprint.id, keeping: fileURL)

        return fileURL
    }

    // MARK: - Helpers
    private func cleanupOldVersions(for blueprintId: UUID, keeping url: URL) {
        guard let urls = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else { return }
        let prefix = blueprintId.uuidString
        let keepName = url.lastPathComponent // Use filename for robust comparison
        for candidate in urls where candidate.lastPathComponent.hasPrefix(prefix) && candidate.lastPathComponent != keepName {
            try? fileManager.removeItem(at: candidate)
        }
    }

    // MARK: - Public Maintenance
    /// Deletes all cached versions for a blueprint (used for force-reload scenarios).
    func removeAll(for blueprintId: UUID) {
        guard let urls = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else { return }
        let prefix = blueprintId.uuidString
        for candidate in urls where candidate.lastPathComponent.hasPrefix(prefix) {
            try? fileManager.removeItem(at: candidate)
        }
    }
    
    /// Removes cached files for blueprints that no longer exist in the database.
    /// Call this after refreshing project data to clean up orphaned files.
    func cleanupOrphanedFiles(existingBlueprintIds: Set<UUID>) {
        guard let urls = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else { return }
        
        for url in urls {
            let filename = url.lastPathComponent
            // Extract blueprint ID from filename (format: "uuid-timestamp.ext")
            let components = filename.split(separator: "-")
            guard components.count >= 2,
                  let blueprintIdString = components.first,
                  let blueprintId = UUID(uuidString: String(blueprintIdString)) else {
                continue
            }
            
            // If this blueprint ID is not in the existing set, remove the file
            if !existingBlueprintIds.contains(blueprintId) {
                try? fileManager.removeItem(at: url)
                print("🗑️ ProjectAssetCache: Removed orphaned file for blueprint \(blueprintId)")
            }
        }
    }
} 