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
        didSet { Task { await loadCurrentFile() } }
    }

    // The file to be previewed by Viewfinder
    @Published private(set) var currentFile: ProjectFile? = nil

    // Loading / error state
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var errorMessage: String? = nil

    // Services / cancellables
    private let blueprintService = BlueprintService() // Used only for signed URLs

    var blueprintServiceAccess: BlueprintService { blueprintService }

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init(project: Project, modeManager: ModeManager) {
        self.project = project
        self.modeManager = modeManager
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
            self.currentBlueprint = self.blueprints.first
        }

        // 2. Always attempt to sync with backend to ensure freshness
        do {
            let snapshot = try await ProjectDetailsCache.shared.sync(projectId: project.id)
            self.phases = snapshot.phases
            self.blueprints = snapshot.blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            self.currentBlueprint = self.blueprints.first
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
        self.currentBlueprint = bps.first
        // Update cache after fetching fresh blueprints for a specific phase
        await ProjectDetailsCache.shared.updateSnapshot(projectId: project.id, phases: self.phases, blueprints: bps)
    }

    // MARK: - Layer switching
    @MainActor
    func switchToLayer(_ blueprint: Blueprint) {
        guard blueprint.id != currentBlueprint?.id else { return }
        currentBlueprint = blueprint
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
            try await blueprintService.deleteBlueprint(id: blueprint.id)
            try await refreshBlueprints(phaseId: phases.first?.id)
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

    // MARK: - Error handling helper
    @MainActor
    func reportError(_ message: String) {
        errorMessage = message
    }

    @MainActor
    func clearError() {
        errorMessage = nil
    }
}
