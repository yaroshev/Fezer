import Foundation
import SwiftUI

// MARK: - Project Drawing Manager

@MainActor
class ProjectDrawingManager: ObservableObject {
    @Published var drawings: [ProjectDrawing] = []
    @Published var drawingsWithUploader: [ProjectDrawingWithUploader] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false
    @Published var isUploading = false
    @Published var uploadProgress: Double = 0.0
    @Published var showingDrawingUpload = false
    @Published var showingDrawingDetail = false
    @Published var selectedDrawing: ProjectDrawing?
    
    private let service = ProjectDrawingService.shared
    
    // MARK: - Load Drawings
    
    func loadDrawings(for projectId: UUID, phaseId: UUID? = nil) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedDrawings = try await service.fetchDrawings(for: projectId, phaseId: phaseId)
            self.drawings = fetchedDrawings
        } catch {
            self.errorMessage = "Failed to load drawings: \(error.localizedDescription)"
            self.showError = true
        }
        
        isLoading = false
    }
    
    func loadDrawingsWithUploader(for projectId: UUID, phaseId: UUID? = nil) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedDrawings = try await service.fetchDrawingsWithUploader(for: projectId, phaseId: phaseId)
            self.drawingsWithUploader = fetchedDrawings
        } catch {
            self.errorMessage = "Failed to load drawings: \(error.localizedDescription)"
            self.showError = true
        }
        
        isLoading = false
    }
    
    // MARK: - Upload Drawing
    
    func uploadDrawing(
        projectId: UUID,
        name: String,
        description: String?,
        fileData: Data,
        fileName: String,
        fileType: String? = nil,
        phaseId: UUID? = nil
    ) async -> Bool {
        isUploading = true
        uploadProgress = 0.0
        errorMessage = nil
        
        // Detect file type if not provided
        let detectedFileType = fileType ?? service.detectFileType(from: fileData, fileName: fileName)
        
        guard let finalFileType = detectedFileType else {
            self.errorMessage = "Could not determine file type"
            self.showError = true
            self.isUploading = false
            return false
        }
        
        // Validate file
        let validation = service.validateFile(data: fileData, fileName: fileName, fileType: finalFileType)
        if !validation.isValid {
            self.errorMessage = validation.error
            self.showError = true
            self.isUploading = false
            return false
        }
        
        do {
            // Simulate upload progress
            uploadProgress = 0.3
            
            let uploadedDrawing = try await service.uploadDrawing(
                projectId: projectId,
                name: name,
                description: description,
                fileData: fileData,
                fileName: fileName,
                fileType: finalFileType,
                phaseId: phaseId
            )
            
            uploadProgress = 1.0
            
            // Add to local arrays
            self.drawings.insert(uploadedDrawing, at: 0)
            
            self.isUploading = false
            return true
            
        } catch {
            self.errorMessage = "Failed to upload drawing: \(error.localizedDescription)"
            self.showError = true
            self.isUploading = false
            return false
        }
    }
    
    // MARK: - Update Drawing
    
    func updateDrawing(id: UUID, name: String?, description: String?) async -> Bool {
        errorMessage = nil
        
        let update = ProjectDrawingUpdate(name: name, description: description)
        
        do {
            let updatedDrawing = try await service.updateDrawing(id: id, update: update)
            
            // Update in local arrays
            if let index = drawings.firstIndex(where: { $0.id == id }) {
                drawings[index] = updatedDrawing
            }
            
            return true
            
        } catch {
            self.errorMessage = "Failed to update drawing: \(error.localizedDescription)"
            self.showError = true
            return false
        }
    }
    
    // MARK: - Delete Drawing
    
    func deleteDrawing(id: UUID) async -> Bool {
        errorMessage = nil
        
        do {
            try await service.deleteDrawing(id: id)
            
            // Remove from local arrays
            self.drawings.removeAll { $0.id == id }
            self.drawingsWithUploader.removeAll { $0.id == id }
            
            return true
            
        } catch {
            self.errorMessage = "Failed to delete drawing: \(error.localizedDescription)"
            self.showError = true
            return false
        }
    }
    
    // MARK: - Get File URL
    
    func getFileURL(for drawing: ProjectDrawing) async -> URL? {
        return await service.getFileURL(for: drawing)
    }
    
    func getSignedURL(for drawing: ProjectDrawing) async -> URL? {
        do {
            return try await service.getSignedURL(for: drawing)
        } catch {
            self.errorMessage = "Failed to get file URL: \(error.localizedDescription)"
            self.showError = true
            return nil
        }
    }
    
    // MARK: - Download File
    
    func downloadFile(for drawing: ProjectDrawing) async -> Data? {
        do {
            return try await service.downloadFile(for: drawing)
        } catch {
            self.errorMessage = "Failed to download file: \(error.localizedDescription)"
            self.showError = true
            return nil
        }
    }
    
    // MARK: - Helper Methods
    
    func clearError() {
        errorMessage = nil
        showError = false
    }
    
    func refreshDrawings(for projectId: UUID, phaseId: UUID? = nil) async {
        await loadDrawings(for: projectId, phaseId: phaseId)
    }
    
    // MARK: - File Statistics
    
    func getTotalFileSize() -> Int64 {
        return drawings.reduce(0) { $0 + $1.fileSize }
    }
    
    func getDrawingCount() -> Int {
        return drawings.count
    }
    
    func getDrawingsByType() -> [String: Int] {
        let grouped = Dictionary(grouping: drawings) { drawing in
            if drawing.isPDF {
                return "PDF"
            } else if drawing.isImage {
                return "Image"
            } else {
                return "Other"
            }
        }
        
        return grouped.mapValues { $0.count }
    }
}

// MARK: - Convenience Extensions

extension ProjectDrawingManager {
    func formattedTotalFileSize() -> String {
        ByteCountFormatter.string(fromByteCount: getTotalFileSize(), countStyle: .file)
    }
} 