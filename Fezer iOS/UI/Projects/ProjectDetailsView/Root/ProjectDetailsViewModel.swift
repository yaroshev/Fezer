import SwiftUI
import Combine
import UniformTypeIdentifiers

/// ViewModel acting as façade for the new Project Details flow.
@MainActor
final class ProjectDetailsViewModel: ObservableObject {
    // Published state
    @Published private(set) var project: Project
    @Published var modeManager: ModeManager

    // Data fetched from backend
    @Published private(set) var phases: [ProjectPhase] = []
    @Published private(set) var blueprints: [Blueprint] = []
    @Published private(set) var currentBlueprint: Blueprint? = nil {
        didSet { 
            if let blueprint = currentBlueprint {
                // Persist the selected file
                FileSelectionManager.shared.setLastOpenedFile(blueprintId: blueprint.id, for: project.id)
            }
            Task { await loadCurrentFile() } 
        }
    }
    @Published var selectedPhase: ProjectPhase? = nil

    /// IDs of blueprints/pages that participate in the unified alignment canvas.
    /// Defaults to all available blueprints once they are fetched.
    @Published var alignmentScope: Set<UUID> = []

    // The file to be previewed by Viewfinder
    @Published private(set) var currentFile: ProjectFile? = nil

    // Loading / error state
    @Published private(set) var isLoading: Bool = false
    @Published var errorMessage: String? = nil
    @Published private(set) var infoMessage: String? = nil

    // Services / cancellables
    private let blueprintService = BlueprintService() // Used only for signed URLs

    var blueprintServiceAccess: BlueprintService { blueprintService }

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init(project: Project, modeManager: ModeManager) {
        self.project = project
        self.modeManager = modeManager
        
        // Forward mode manager changes to this view model so views update when the active mode changes
        modeManager.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(forName: NotificationNames.blueprintPageChanged, object: nil, queue: .main) { [weak self] note in
            guard let self else { return }
            let pid = note.userInfo?["pageId"] as? UUID
            Task { @MainActor in
                guard let pid, let bp = self.blueprints.first(where: { $0.id == pid }) else { return }
                self.switchToLayer(bp)
            }
        }

        Task { await loadInitialData() }
        // Listen for global events / errors here later
    }

    // MARK: - Data loading

    @MainActor
    private func loadInitialData() async {
        isLoading = true
        // 1. Try to serve data from cache first for snappy UI
        if let cached = await ProjectDetailsCache.shared.cachedSnapshot(for: project.id) {
            self.phases = cached.phases
            self.blueprints = cached.blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            // Try to restore the last opened file
            self.currentBlueprint = getPreferredBlueprint(from: self.blueprints)
        }

        // 2. Always attempt to sync with backend to ensure freshness
        do {
            let snapshot = try await ProjectDetailsCache.shared.sync(projectId: project.id)
            self.phases = snapshot.phases
            self.blueprints = snapshot.blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            // Try to restore the last opened file after fresh data
            self.currentBlueprint = getPreferredBlueprint(from: self.blueprints)
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    func refreshBlueprints(phaseId: UUID?) async throws {
        let bps = try await ProjectDetailsPort.IN.fetchBlueprints(projectId: project.id, phaseId: phaseId, showUnassigned: phaseId == nil)
        self.blueprints = bps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if alignmentScope.isEmpty {
            alignmentScope = Set(blueprints.map { $0.id })
        } else {
            alignmentScope = alignmentScope.intersection(Set(blueprints.map { $0.id }))
        }
        
        #if DEBUG
        print("[ViewModel] Refreshed blueprints for phase \(phaseId?.uuidString ?? "nil"), found \(bps.count) blueprints")
        #endif
        
        // Preserve current blueprint if it still exists, otherwise use preferred selection
        if let current = currentBlueprint,
           let stillExists = bps.first(where: { $0.id == current.id }) {
            currentBlueprint = stillExists
            #if DEBUG
            print("[ViewModel] Preserved current blueprint: \(stillExists.displayName)")
            #endif
        } else {
            currentBlueprint = getPreferredBlueprint(from: bps)
            #if DEBUG
            print("[ViewModel] Selected new blueprint: \(currentBlueprint?.displayName ?? "none")")
            #endif
        }
        
        // Update cache after fetching fresh blueprints for a specific phase
        await ProjectDetailsCache.shared.updateSnapshot(projectId: project.id, phases: self.phases, blueprints: bps)
    }
    
    @MainActor
    func refreshBlueprintsForSelectedPhase() async throws {
        try await refreshBlueprints(phaseId: selectedPhase?.id)
    }

    // MARK: - File Selection Logic
    private func getPreferredBlueprint(from blueprints: [Blueprint]) -> Blueprint? {
        guard !blueprints.isEmpty else { return nil }
        
        #if DEBUG
        print("[ViewModel] Selecting preferred blueprint from \(blueprints.count) blueprints")
        #endif
        
        // 1. Try to restore the last opened file for this project
        if let lastOpenedId = FileSelectionManager.shared.getLastOpenedFileId(for: project.id),
           let lastOpened = blueprints.first(where: { $0.id == lastOpenedId }) {
            #if DEBUG
            print("[ViewModel] Restored last opened file: \(lastOpened.displayName)")
            #endif
            return lastOpened
        }
        
        // 2. Fallback to first blueprint
        let firstBlueprint = blueprints.first
        #if DEBUG
        print("[ViewModel] Using fallback to first blueprint: \(firstBlueprint?.displayName ?? "none")")
        #endif
        return firstBlueprint
    }

    // MARK: - Layer switching
    @MainActor
    func switchToLayer(_ blueprint: Blueprint) {
        guard blueprint.id != currentBlueprint?.id else { return }
        
        #if DEBUG
        print("[ViewModel] Switching to layer: \(blueprint.displayName)")
        #endif
        
        currentBlueprint = blueprint
        
        // If the blueprint is in a different phase than the currently selected phase,
        // update the selected phase to match
        if let blueprintPhaseId = blueprint.phaseId,
           selectedPhase?.id != blueprintPhaseId,
           let matchingPhase = phases.first(where: { $0.id == blueprintPhaseId }) {
            selectedPhase = matchingPhase
            #if DEBUG
            print("[ViewModel] Updated selected phase to match blueprint: \(matchingPhase.name)")
            #endif
        }
    }

    // MARK: - File generation for Viewfinder
    @MainActor
    private func loadCurrentFile() async {
        guard let blueprint = currentBlueprint else { currentFile = nil; return }
        do {
            let url = try await blueprintService.getCachedFileURL(for: blueprint)
            currentFile = ProjectFile(url: url)
        } catch {
            print("[ViewModel] Failed to load signed URL: \(error)")
            errorMessage = error.localizedDescription
            currentFile = nil
        }
    }

    // MARK: - Force reload current layer
    @MainActor
    func forceReloadCurrentLayer() async {
        guard let blueprint = currentBlueprint else { return }
        do {
            let url = try await blueprintService.forceReloadFileURL(for: blueprint)
            self.currentFile = ProjectFile(url: url)
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Comprehensive refresh
    @MainActor
    func refreshAllData() async {
        isLoading = true
        errorMessage = nil
        infoMessage = nil
        
        // Store previous state for change detection
        let previousBlueprintIds = Set(blueprints.map { $0.id })
        _ = blueprints.count
        
        do {
            // 1. Force refresh phases and blueprints from backend (ignores cache timestamps)
            let snapshot = try await ProjectDetailsCache.shared.forceSync(projectId: project.id)
            self.phases = snapshot.phases
            self.blueprints = snapshot.blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            // Update alignment scope if empty (first launch) to include all blueprints
            if self.alignmentScope.isEmpty {
                self.alignmentScope = Set(self.blueprints.map { $0.id })
            }
            
            // 2. Clean up orphaned cached files
            let existingBlueprintIds = Set(self.blueprints.map { $0.id })
            await ProjectAssetCache.shared.cleanupOrphanedFiles(existingBlueprintIds: existingBlueprintIds)
            
            // 3. Detect and report changes
            let currentBlueprintIds = Set(self.blueprints.map { $0.id })
            let deletedIds = previousBlueprintIds.subtracting(currentBlueprintIds)
            let addedIds = currentBlueprintIds.subtracting(previousBlueprintIds)
            
            if !deletedIds.isEmpty || !addedIds.isEmpty {
                var changeMessage = ""
                if !deletedIds.isEmpty {
                    changeMessage += "\(deletedIds.count) file\(deletedIds.count == 1 ? "" : "s") removed"
                }
                if !addedIds.isEmpty {
                    if !changeMessage.isEmpty { changeMessage += ", " }
                    changeMessage += "\(addedIds.count) file\(addedIds.count == 1 ? "" : "s") added"
                }
                changeMessage += " from database"
                
                // Show change notification briefly
                infoMessage = changeMessage
                // Clear the message after 3 seconds
                Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000) // 3 seconds
                    await MainActor.run {
                        if self.infoMessage == changeMessage {
                            self.infoMessage = nil
                        }
                    }
                }
            }
            
            // 4. Set current blueprint (preserve current if still exists, otherwise use preferred selection)
            if let current = currentBlueprint,
               let stillExists = blueprints.first(where: { $0.id == current.id }) {
                currentBlueprint = stillExists
            } else {
                currentBlueprint = getPreferredBlueprint(from: blueprints)
            }
            
            // 5. Force reload the current file
            if let blueprint = currentBlueprint {
                let url = try await blueprintService.forceReloadFileURL(for: blueprint)
                self.currentFile = ProjectFile(url: url)
            }
            
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Revision gallery support
    @Published var galleryBlueprints: [Blueprint] = []
    @Published var isShowingGallery: Bool = false

    @MainActor
    func presentRevisionGallery(for blueprint: Blueprint) {
        // Group by name for now – all blueprints with same displayName treated as revisions
        let group = blueprints.filter { $0.displayName == blueprint.displayName }.sorted { $0.createdAt > $1.createdAt }
        self.galleryBlueprints = group
        self.isShowingGallery = true
    }

    // MARK: - Add blueprint via FileImporter
    func addBlueprintFromURL(_ url: URL) async {
        do {
            let data = try Data(contentsOf: url)
            let mimeType = mimeTypeForURL(url)
            _ = try await ProjectDetailsPort.OUT.addBlueprint(
                to: project.id,
                name: url.deletingPathExtension().lastPathComponent,
                description: nil,
                fileData: data,
                fileName: url.lastPathComponent,
                fileType: mimeType,
                phaseId: phases.first?.id
            )
            try await refreshBlueprints(phaseId: phases.first?.id)
        } catch {
            print("[ViewModel] Failed to add blueprint: \(error)")
            await MainActor.run { self.errorMessage = error.localizedDescription }
        }
    }

    private func mimeTypeForURL(_ url: URL) -> String {
        if let type = UTType(filenameExtension: url.pathExtension) {
            return type.preferredMIMEType ?? "application/octet-stream"
        }
        return "application/octet-stream"
    }

    // MARK: - Delete blueprint (page/revision)
    @MainActor
    func deleteBlueprint(_ blueprint: Blueprint) async {
        do {
            // Check if we're deleting the currently open file
            let isDeletingCurrentFile = currentBlueprint?.id == blueprint.id
            
            try await blueprintService.deleteBlueprint(id: blueprint.id)
            try await refreshBlueprints(phaseId: phases.first?.id)
            
            // If we deleted the current file, clear the persistence
            if isDeletingCurrentFile {
                FileSelectionManager.shared.clearLastOpenedFile(for: project.id)
            }
            
            // If deleting from gallery, update galleryBlueprints
            if isShowingGallery {
                galleryBlueprints.removeAll { $0.id == blueprint.id }
                if galleryBlueprints.isEmpty {
                    isShowingGallery = false
                }
            }
        } catch {
            await MainActor.run { self.errorMessage = error.localizedDescription }
        }
    }
    
    // MARK: - Move blueprint to phase
    @MainActor
    func moveBlueprint(_ blueprint: Blueprint, to phaseId: UUID?) async {
        do {
            try await blueprintService.moveBlueprint(blueprint, to: phaseId)
            // Refresh the current phase view to reflect the change
            try await refreshBlueprintsForSelectedPhase()
        } catch {
            await MainActor.run { self.errorMessage = error.localizedDescription }
        }
    }

    /// Deletes a phase on the server and refreshes local phase/blueprint state.
    @MainActor
    func deletePhase(_ phase: ProjectPhase) async {
        do {
            if let obj = try await Store.shared.object(id: phase.id), obj.isProjectPhase {
                try await Store.shared.archiveProjectPhase(id: phase.id)
            } else {
                try await ProjectPhaseService.shared.deletePhase(phase)
            }
            phases.removeAll { $0.id == phase.id }
            if selectedPhase?.id == phase.id {
                selectedPhase = phases.first
            }
            try await refreshBlueprints(phaseId: selectedPhase?.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Reloads phases (and blueprints for the current selection) after create/update phase in v2.
    /// - Parameter blueprintPhaseId: Pass the UI’s selected phase when it is not mirrored on `selectedPhase` (e.g. PM mode).
    @MainActor
    func refreshPhasesAfterMutation(blueprintPhaseId: UUID? = nil) async {
        let pid = blueprintPhaseId ?? selectedPhase?.id
        do {
            let snap = try await ProjectDetailsCache.shared.forceSync(projectId: project.id)
            phases = snap.phases
            try await refreshBlueprints(phaseId: pid)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Persists the custom title for the unassigned drawings pill (project `api.object` meta).
    @MainActor
    func saveUnassignedPhaseLabel(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let label: String? = trimmed.isEmpty ? nil : trimmed
        do {
            try await Store.shared.updateProjectUnassignedPhaseLabel(projectId: project.id, label: label)
            // `getOrFetchProject` returns stale list cache; always re-read `api.object` after meta updates.
            if let updated = await ProjectManager.shared.refreshProjectFromStore(id: project.id) {
                project = updated
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Error handling helper
    @MainActor
    func reportError(_ message: String) {
        errorMessage = message
    }

    @MainActor
    func clearError() {
        errorMessage = nil
    }
    
    @MainActor
    func clearInfo() {
        infoMessage = nil
    }

    // MARK: - Project update
    /// Refreshes the project from the backend (e.g. after assigning company).
    @MainActor
    func refreshProject() async {
        if let updated = await ProjectManager.shared.refreshProjectFromStore(id: project.id) {
            project = updated
        }
    }

    // MARK: - Project switching
    /// Switches the view model to display a different project and reloads all related data.
    /// - Parameter newProject: The project the user selected to switch to.
    @MainActor
    func switchProject(to newProject: Project) {
        // If the user selected the same project we are already on, do nothing.
        guard newProject.id != project.id else { return }

        // Reset state before loading the new project
        project = newProject
        phases = []
        blueprints = []
        currentBlueprint = nil
        selectedPhase = nil
        currentFile = nil
        errorMessage = nil
        infoMessage = nil

        // Kick off a fresh load for the newly-selected project
        Task { await loadInitialData() }
    }
}
