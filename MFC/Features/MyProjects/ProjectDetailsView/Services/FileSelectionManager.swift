import Foundation

/// Manages persistence of the last opened file for each project.
/// This ensures that when users return to a project, they see the same file they were last viewing.
@MainActor
final class FileSelectionManager: ObservableObject {
    static let shared = FileSelectionManager()
    
    private let userDefaults = UserDefaults.standard
    private let lastOpenedFileKey = "last_opened_file_per_project"
    
    private init() {}
    
    /// Sets the last opened file for a specific project
    /// - Parameters:
    ///   - blueprintId: The ID of the blueprint that was opened
    ///   - projectId: The ID of the project
    func setLastOpenedFile(blueprintId: UUID, for projectId: UUID) {
        var lastOpenedFiles = getLastOpenedFiles()
        lastOpenedFiles[projectId.uuidString] = blueprintId.uuidString
        saveLastOpenedFiles(lastOpenedFiles)
        
        #if DEBUG
        print("[FileSelectionManager] Set last opened file: \(blueprintId) for project: \(projectId)")
        #endif
    }
    
    /// Gets the ID of the last opened file for a specific project
    /// - Parameter projectId: The ID of the project
    /// - Returns: The UUID of the last opened blueprint, or nil if none exists
    func getLastOpenedFileId(for projectId: UUID) -> UUID? {
        let lastOpenedFiles = getLastOpenedFiles()
        guard let blueprintIdString = lastOpenedFiles[projectId.uuidString],
              let blueprintId = UUID(uuidString: blueprintIdString) else {
            #if DEBUG
            print("[FileSelectionManager] No last opened file found for project: \(projectId)")
            #endif
            return nil
        }
        
        #if DEBUG
        print("[FileSelectionManager] Retrieved last opened file: \(blueprintId) for project: \(projectId)")
        #endif
        return blueprintId
    }
    
    /// Clears the last opened file for a specific project
    /// - Parameter projectId: The ID of the project
    func clearLastOpenedFile(for projectId: UUID) {
        var lastOpenedFiles = getLastOpenedFiles()
        lastOpenedFiles.removeValue(forKey: projectId.uuidString)
        saveLastOpenedFiles(lastOpenedFiles)
        
        #if DEBUG
        print("[FileSelectionManager] Cleared last opened file for project: \(projectId)")
        #endif
    }
    
    /// Clears all stored last opened file data
    func clearAllLastOpenedFiles() {
        userDefaults.removeObject(forKey: lastOpenedFileKey)
        
        #if DEBUG
        print("[FileSelectionManager] Cleared all last opened files")
        #endif
    }
    
    // MARK: - Private Helpers
    
    private func getLastOpenedFiles() -> [String: String] {
        return userDefaults.dictionary(forKey: lastOpenedFileKey) as? [String: String] ?? [:]
    }
    
    private func saveLastOpenedFiles(_ files: [String: String]) {
        userDefaults.set(files, forKey: lastOpenedFileKey)
    }
} 