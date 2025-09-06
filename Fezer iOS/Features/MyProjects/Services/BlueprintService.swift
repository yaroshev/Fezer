import Foundation
import SwiftUI

@MainActor
class BlueprintService: ObservableObject {
    @Published var blueprintState: BlueprintState = .empty
    @Published var currentBlueprint: Blueprint?
    @Published var isLoading = false
    
    private let projectDrawingService = ProjectDrawingService.shared
    
    init() {}
    
    // MARK: - Load Blueprints for Project
    func loadBlueprints(for projectId: UUID, phaseId: UUID? = nil, showUnassigned: Bool = false) async {
        await MainActor.run {
            blueprintState = .loading
            isLoading = true
        }
        
        do {
            print("🐛 DEBUG: Starting to load blueprints for project: \(projectId)")
            let projectDrawings: [ProjectDrawing]
            if showUnassigned {
                projectDrawings = try await projectDrawingService.fetchUnassignedDrawings(for: projectId)
            } else {
                projectDrawings = try await projectDrawingService.fetchDrawings(for: projectId, phaseId: phaseId)
            }
            print("🐛 DEBUG: Successfully fetched \(projectDrawings.count) project drawings")
            
            // Convert ProjectDrawings to Blueprints (filter for PDFs/images only)
            let blueprints = projectDrawings
                .filter { drawing in
                    let fileType = drawing.fileType.lowercased()
                    return fileType == "application/pdf" ||
                           fileType.hasPrefix("image/")
                }
                .map { Blueprint(from: $0) }
            
            print("🐛 DEBUG: Converted to \(blueprints.count) blueprints after filtering")
            
            await MainActor.run {
                if blueprints.isEmpty {
                    print("🐛 DEBUG: Setting blueprint state to .empty")
                    blueprintState = .empty
                } else {
                    print("🐛 DEBUG: Setting blueprint state to .loaded with \(blueprints.count) blueprints")
                    blueprintState = .loaded(blueprints)
                    currentBlueprint = blueprints.first
                    print("🐛 DEBUG: Set current blueprint to: \(blueprints.first?.name ?? "nil")")
                }
                isLoading = false
                print("🐛 DEBUG: Blueprint loading complete. Final state: \(blueprintState)")
            }
            
        } catch {
            print("🐛 DEBUG: Error loading blueprints: \(error)")
            print("🐛 DEBUG: Error type: \(type(of: error))")
            if let decodingError = error as? DecodingError {
                print("🐛 DEBUG: Decoding error details: \(decodingError)")
            }
            await MainActor.run {
                blueprintState = .error(error.localizedDescription)
                isLoading = false
            }
        }
    }
    
    // MARK: - Add Blueprint
    func addBlueprint(
        to projectId: UUID,
        name: String,
        description: String?,
        fileData: Data,
        fileName: String,
        fileType: String,
        phaseId: UUID? = nil
    ) async throws -> Blueprint {
        await MainActor.run {
            isLoading = true
        }
        
        do {
            let projectDrawing = try await projectDrawingService.uploadDrawing(
                projectId: projectId,
                name: name,
                description: description,
                fileData: fileData,
                fileName: fileName,
                fileType: fileType,
                phaseId: phaseId
            )
            
            let blueprint = Blueprint(from: projectDrawing)
            
            // Update state with new blueprint
            await MainActor.run {
                switch blueprintState {
                case .empty, .error:
                    blueprintState = .loaded([blueprint])
                    currentBlueprint = blueprint
                case .loaded(let existing):
                    let updated = [blueprint] + existing
                    blueprintState = .loaded(updated)
                    currentBlueprint = blueprint
                case .loading:
                    break
                }
                isLoading = false
            }
            
            return blueprint
            
        } catch {
            await MainActor.run {
                isLoading = false
            }
            throw error
        }
    }
    
    // MARK: - Select Blueprint
    func selectBlueprint(_ blueprint: Blueprint) {
        print("🔄 DEBUG: BlueprintService selectBlueprint called")
        print("🔄 DEBUG: Previous current blueprint: \(currentBlueprint?.name ?? "nil")")
        print("🔄 DEBUG: Setting current blueprint to: \(blueprint.name) (ID: \(blueprint.id))")
        currentBlueprint = blueprint
        print("🔄 DEBUG: Current blueprint is now: \(currentBlueprint?.name ?? "nil")")
    }
    
    // MARK: - Get Signed URL
    func getSignedURL(for blueprint: Blueprint, expiresIn: TimeInterval = 3600) async throws -> URL {
        // 1. Reuse cached URL if it's still valid
        if let cached = await SignedURLCache.shared.urlIfValid(for: blueprint.id) {
            return cached
        }

        // 2. Convert Blueprint to ProjectDrawing for the service call
        let projectDrawing = ProjectDrawing(
            id: blueprint.id,
            projectId: blueprint.projectId,
            name: blueprint.name,
            description: blueprint.description,
            filePath: blueprint.filePath,
            fileName: blueprint.fileName,
            fileSize: blueprint.fileSize,
            fileType: blueprint.fileType,
            uploadedBy: blueprint.uploadedBy,
            createdAt: blueprint.createdAt,
            updatedAt: blueprint.updatedAt ?? blueprint.createdAt,
            isActive: blueprint.isActive,
            phaseId: blueprint.phaseId
        )

        let url = try await projectDrawingService.getSignedURL(for: projectDrawing, expiresIn: expiresIn)
        await SignedURLCache.shared.store(url: url, for: blueprint.id, expiresIn: expiresIn)
        return url
    }
    
    // MARK: - Delete Blueprint
    func deleteBlueprint(id: UUID) async throws {
        try await projectDrawingService.deleteDrawing(id: id)
        await MainActor.run {
            if case .loaded(let blueprints) = blueprintState {
                let updated = blueprints.filter { $0.id != id }
                blueprintState = updated.isEmpty ? .empty : .loaded(updated)
                if currentBlueprint?.id == id {
                    currentBlueprint = updated.first
                }
            }
        }
    }
    
    // MARK: - Get Available Blueprints
    var availableBlueprints: [Blueprint] {
        switch blueprintState {
        case .loaded(let blueprints):
            return blueprints
        default:
            return []
        }
    }
    
    // MARK: - State Helpers
    var hasBlueprints: Bool {
        switch blueprintState {
        case .loaded(let blueprints):
            return !blueprints.isEmpty
        default:
            return false
        }
    }
    
    var isEmpty: Bool {
        switch blueprintState {
        case .empty:
            return true
        case .loaded(let blueprints):
            return blueprints.isEmpty
        default:
            return false
        }
    }
    
    var errorMessage: String? {
        switch blueprintState {
        case .error(let message):
            return message
        default:
            return nil
        }
    }
    
    // MARK: - Asset Cache Helper
    func getCachedFileURL(for blueprint: Blueprint) async throws -> URL {
        return try await ProjectAssetCache.shared.localURL(for: blueprint) {
            try await self.getSignedURL(for: blueprint)
        }
    }

    // MARK: - Force Reload Helper
    /// Purges both URL + file caches and returns a fresh local file URL.
    func forceReloadFileURL(for blueprint: Blueprint) async throws -> URL {
        await SignedURLCache.shared.invalidate(blueprintId: blueprint.id)
        await ProjectAssetCache.shared.removeAll(for: blueprint.id)
        return try await getCachedFileURL(for: blueprint)
    }
    
    // MARK: - Move Blueprint to Phase
    /// Move a blueprint to a different phase by updating its phaseId
    func moveBlueprint(_ blueprint: Blueprint, to phaseId: UUID?) async throws {
        let update = ProjectDrawingUpdate(phaseId: phaseId)
        let updatedDrawing = try await projectDrawingService.updateDrawing(id: blueprint.id, update: update)
        
        // Update local state if needed
        await MainActor.run {
            if case .loaded(let blueprints) = blueprintState {
                let updated = blueprints.map { bp in
                    if bp.id == blueprint.id {
                        return Blueprint(from: updatedDrawing)
                    }
                    return bp
                }
                blueprintState = .loaded(updated)
                
                // Update current blueprint if it was the one moved
                if currentBlueprint?.id == blueprint.id {
                    currentBlueprint = Blueprint(from: updatedDrawing)
                }
            }
        }
    }
} 