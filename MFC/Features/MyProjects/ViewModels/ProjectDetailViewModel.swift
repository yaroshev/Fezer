import SwiftUI
import Foundation
import Combine

@MainActor
class ProjectDetailViewModel: ObservableObject {
    // MARK: - Sheet Presentation
    /// Centralised sheet presenter
    @Published var presentedSheet: ProjectSheet? = nil
    
    // MARK: - Task Pin State
    @Published var selectedPinId: UUID? = nil
    @Published var showingPinCreation = false
    @Published var pendingPinLocation: CGPoint?
    @Published var showingPinPreview = false
    @Published var previewPinLocation: CGPoint = .zero

    // MARK: - Viewport State
    @Published var viewportState: ViewportState?
    @Published var currentZoomLevel: Double = 1.0
    @Published var currentCenterPoint: CGPoint = .zero
    
    // MARK: - Auxiliary UI State
    @Published var showingLevelMenu = false
    
    // Blueprint state - published to ensure UI updates
    @Published var blueprintState: BlueprintState = .empty
    @Published var currentBlueprint: Blueprint?
    @Published var isLoadingBlueprints = false
    
    // MARK: - Phase State
    @Published var phases: [ProjectPhase] = []
    @Published var currentPhase: ProjectPhase? = nil
    private let phaseService = ProjectPhaseService.shared
    
    // MARK: - Alignment Pin State
    @Published var isAlignmentMode = false
    @Published var alignmentPins: [AlignmentPin] = []

    let project: Project
    private let blueprintService = BlueprintService()
    private let coordinateManager = ProjectCoordinateManager.shared
    private let taskPinManager = TaskPinManager.shared
    private let alignmentPinManager = AlignmentPinManager.shared
    private var cancellables = Set<AnyCancellable>()
    
    init(project: Project) {
        self.project = project
        
        // Observe blueprint service changes using Combine
        blueprintService.$blueprintState
            .receive(on: DispatchQueue.main)
            .assign(to: \.blueprintState, on: self)
            .store(in: &cancellables)
            
        blueprintService.$currentBlueprint
            .receive(on: DispatchQueue.main)
            .sink { [weak self] blueprint in
                self?.currentBlueprint = blueprint
                // Preload new blueprint to prevent black screen transitions
                if blueprint != nil {
                    self?.preloadCurrentBlueprint()
                }
            }
            .store(in: &cancellables)
            
        blueprintService.$isLoading
            .receive(on: DispatchQueue.main)
            .assign(to: \.isLoadingBlueprints, on: self)
            .store(in: &cancellables)
        
        // Observe coordinate manager changes
        coordinateManager.$viewportState
            .receive(on: DispatchQueue.main)
            .assign(to: \.viewportState, on: self)
            .store(in: &cancellables)
        
        // Observe task pin manager changes
        taskPinManager.$selectedPinId
            .receive(on: DispatchQueue.main)
            .assign(to: \.selectedPinId, on: self)
            .store(in: &cancellables)
        
        taskPinManager.$showPinCreationMode
            .receive(on: DispatchQueue.main)
            .assign(to: \.showingPinCreation, on: self)
            .store(in: &cancellables)
        
        taskPinManager.$pendingPinLocation
            .receive(on: DispatchQueue.main)
            .assign(to: \.pendingPinLocation, on: self)
            .store(in: &cancellables)
        
        // Observe phase service changes
        phaseService.$phases
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phases in
                self?.phases = phases
                if let current = self?.currentPhase, phases.contains(where: { $0.id == current.id }) {
                    // keep current
                } else {
                    self?.currentPhase = phases.first
                }
            }
            .store(in: &cancellables)
        
        // Observe phase changes and reload blueprints
        $currentPhase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phase in
                guard let self = self else { return }
                Task {
                    if let phaseId = phase?.id {
                        // Load blueprints for specific phase
                        await self.blueprintService.loadBlueprints(for: self.project.id, phaseId: phaseId, showUnassigned: false)
                    } else {
                        // Load unassigned blueprints when no phase is selected
                        await self.blueprintService.loadBlueprints(for: self.project.id, phaseId: nil, showUnassigned: true)
                    }
                }
            }
            .store(in: &cancellables)
        
        // Observe alignment pin changes
        alignmentPinManager.$alignmentPins
            .receive(on: DispatchQueue.main)
            .assign(to: \.alignmentPins, on: self)
            .store(in: &cancellables)
        
        initializeProject()
    }
    
    // MARK: - Project Initialization
    private func initializeProject() {
        Task {
            await loadPhases()
            if let phaseId = currentPhase?.id {
                await blueprintService.loadBlueprints(for: project.id, phaseId: phaseId, showUnassigned: false)
            } else {
                await blueprintService.loadBlueprints(for: project.id, phaseId: nil, showUnassigned: true)
            }
            await initializeCoordinateSystem()
            await loadTaskPins()
            
            // Initialize alignment pins for current layer
            if let currentBlueprint = currentBlueprint {
                alignmentPinManager.switchToLayer(currentBlueprint.id)
            }
        }
    }
    
    // MARK: - Blueprint Management
    
    // Initialize coordinate system after blueprints are loaded
    private func initializeCoordinateSystem() async {
        guard case .loaded(let blueprints) = blueprintState else { return }
        await coordinateManager.initializeCoordinateSystem(for: project.id, blueprints: blueprints)
    }
    
    // Load task pins
    private func loadTaskPins() async {
        await taskPinManager.loadTaskPins(for: project.id, layerId: currentBlueprint?.id)
    }
    
    // Load project phases
    private func loadPhases() async {
        await phaseService.fetchPhases(for: project.id)
        await MainActor.run {
            self.phases = phaseService.phases
            self.currentPhase = phaseService.phases.first
        }
    }
    
    // Preload current blueprint to prevent black screen
    private func preloadCurrentBlueprint() {
        guard let blueprint = currentBlueprint else { return }
        
        Task {
            // Preload optimized version in background
            if blueprint.isImage, let url = URL(string: blueprint.filePath) {
                let identifier = blueprint.id.uuidString
                _ = await ImageOptimizationService.shared.processImageData(
                    try Data(contentsOf: url),
                    identifier: identifier
                )
            }
        }
    }
    
    var hasBlueprints: Bool {
        switch blueprintState {
        case .loaded(let blueprints):
            return !blueprints.isEmpty
        default:
            return false
        }
    }
    
    func addBlueprintTapped() {
        presentedSheet = .addBlueprint
    }
    
    func refreshBlueprints() {
        Task {
            if let phaseId = currentPhase?.id {
                await blueprintService.loadBlueprints(for: project.id, phaseId: phaseId, showUnassigned: false)
            } else {
                await blueprintService.loadBlueprints(for: project.id, phaseId: nil, showUnassigned: true)
            }
        }
    }
    
    // Access to blueprint service for sheets
    var blueprintServiceAccess: BlueprintService {
        blueprintService
    }
    
    // MARK: - Task Pin Management
    
    /// Handle task pin tap
    func handlePinTap(_ pinId: UUID, containerSize: CGSize = CGSize(width: 375, height: 667)) {
        taskPinManager.selectPin(withId: pinId)
        
        // Find the pin to get its screen position
        if let pin = taskPinManager.taskPins.first(where: { $0.taskId == pinId }),
           let currentBlueprint = currentBlueprint {
            
            // Calculate screen position for preview popup
            let screenPosition = CGPoint(
                x: pin.projectCoordinate.x <= 1 ?
                    pin.projectCoordinate.x * containerSize.width :
                    pin.projectCoordinate.x,
                y: pin.projectCoordinate.y <= 1 ?
                    pin.projectCoordinate.y * containerSize.height :
                    pin.projectCoordinate.y
            )
            
            previewPinLocation = screenPosition
            showingPinPreview = true
            
            // Auto-open full detail after 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                if self.showingPinPreview && self.selectedPinId == pinId {
                    self.showingPinPreview = false
                    self.presentedSheet = .taskDetail
                }
            }
        } else {
            // Fallback to immediate detail sheet
            presentedSheet = .taskDetail
        }
    }
    
    /// Handle preview tap to immediately open full detail
    func handlePreviewTap() {
        showingPinPreview = false
        presentedSheet = .taskDetail
    }
    
    /// Dismiss preview without opening detail
    func dismissPreview() {
        showingPinPreview = false
        taskPinManager.deselectPin()
    }
    
    /// Handle task pin long press
    func handlePinLongPress(_ pinId: UUID) {
        taskPinManager.selectPin(withId: pinId)
        // Show context menu or edit options
    }
    
    /// Handle document tap for pin creation
    func handleDocumentTap(at location: CGPoint) {
        // Ignore taps while in alignment mode
        if isAlignmentMode { return }
        guard let currentBlueprint = currentBlueprint else { return }
        
        // Dismiss preview if showing
        if showingPinPreview {
            showingPinPreview = false
            taskPinManager.deselectPin()
            return
        }
        
        if showingPinCreation {
            // Create new pin at tapped location
            taskPinManager.pendingPinLocation = location
            presentedSheet = .addTask
        } else {
            // Deselect any selected pin
            taskPinManager.deselectPin()
            // Close any open sheet
            presentedSheet = nil
        }
    }
    
    /// Get task pins for current layer
    func getTaskPins() -> [TaskPin] {
        guard let currentBlueprint = currentBlueprint else { 
            print("🚫 ProjectDetailViewModel.getTaskPins(): No current blueprint")
            return [] 
        }
        
        let allPins = taskPinManager.taskPins
        print("🎯 ProjectDetailViewModel.getTaskPins(): Blueprint \(currentBlueprint.id)")
        print("🎯 ProjectDetailViewModel.getTaskPins(): TaskPinManager has \(allPins.count) pins")
        
        // Filter pins to show only those for the current layer
        let filteredPins = allPins.filter { pin in
            return pin.task.layerId == currentBlueprint.id
        }
        
        print("🎯 ProjectDetailViewModel.getTaskPins(): Returning \(filteredPins.count) pins for layer \(currentBlueprint.id)")
        for (index, pin) in filteredPins.enumerated() {
            print("   Pin \(index + 1): '\(pin.task.title)' at \(pin.projectCoordinate)")
        }
        
        return filteredPins
    }
    
    /// Enter pin creation mode
    func enterPinCreationMode() {
        taskPinManager.enterPinCreationMode()
    }
    
    /// Exit pin creation mode
    func exitPinCreationMode() {
        taskPinManager.exitPinCreationMode()
    }
    
    /// Get selected pin
    var selectedPin: TaskPin? {
        return taskPinManager.selectedPin
    }
    
    // MARK: - Viewport Management
    
    /// Update viewport state
    func updateViewport(centerPoint: CGPoint, zoomLevel: Double) {
        guard let currentBlueprint = currentBlueprint else { return }
        
        currentCenterPoint = centerPoint
        currentZoomLevel = zoomLevel
        
        coordinateManager.updateViewportState(
            centerPoint: centerPoint,
            zoomLevel: zoomLevel,
            layerId: currentBlueprint.id
        )
    }
    
    /// Switch to different layer while preserving viewport
    func switchToLayer(_ blueprint: Blueprint) {
        guard let currentBlueprint = currentBlueprint else {
            blueprintService.selectBlueprint(blueprint)
            alignmentPinManager.switchToLayer(blueprint.id)
            return
        }
        
        // Check if we have alignment between these layers
        if let transform = alignmentPinManager.getTransform(from: currentBlueprint.id, to: blueprint.id) {
            // Use alignment-based viewport preservation
            let currentViewportCenter = CGPoint(x: currentCenterPoint.x, y: currentCenterPoint.y)
            let transformedCenter = currentViewportCenter.applying(transform)
            
            // Store the transformed viewport for the new layer
            coordinateManager.updateViewportState(
                centerPoint: transformedCenter,
                zoomLevel: currentZoomLevel,
                layerId: blueprint.id
            )
        } else {
            // Fallback to old viewport preservation
            if let preservedViewport = coordinateManager.preserveViewport(
                from: currentBlueprint.id,
                to: blueprint.id,
                currentCenter: currentCenterPoint,
                currentZoom: currentZoomLevel
            ) {
                // The viewport will be applied when the new layer loads
            }
        }
        
        // Switch blueprint
        blueprintService.selectBlueprint(blueprint)
        
        // Switch alignment pins to new layer
        alignmentPinManager.switchToLayer(blueprint.id)
        
        // Switch task pins to new layer
        Task {
            await taskPinManager.switchToLayer(blueprint.id, for: project.id)
        }
    }
    
    // MARK: - Sheet Presentation Helpers

    func presentAttendance() { presentedSheet = .attendance }
    func presentActiveTasks() { presentedSheet = .activeTasks }
    func presentCompletedTasks() { presentedSheet = .completedTasks }
    func presentAddLevel() { presentedSheet = .addLevel }
    func presentCreateTask() { 
        // If we have a blueprint, enter pin creation mode
        if currentBlueprint != nil {
            enterPinCreationMode()
        } else {
            // If no blueprint, show regular task creation sheet
            presentedSheet = .createTask
        }
    }
    func presentTaskDetail() { 
        if selectedPinId != nil {
            presentedSheet = .taskDetail
        }
    }
    
    // MARK: - Coordinate System Access
    
    /// Access to coordinate manager for view components
    var coordinateManagerAccess: ProjectCoordinateManager {
        coordinateManager
    }
    
    /// Access to task pin manager for view components
    var taskPinManagerAccess: TaskPinManager {
        taskPinManager
    }
    
    /// Access to alignment pin manager for view components
    var alignmentPinManagerAccess: AlignmentPinManager {
        alignmentPinManager
    }
    
    /// Check if coordinate system is ready
    var isCoordinateSystemReady: Bool {
        coordinateManager.isInitialized
    }
    
    /// Get current layer mapping
    var currentLayerMapping: LayerMapping? {
        guard let currentBlueprint = currentBlueprint else { return nil }
        return coordinateManager.getLayerMapping(for: currentBlueprint.id)
    }
    
    /// Instantly place a pin at the center and open the create task sheet
    func instantPinAndCreateTask() {
        guard let blueprint = currentBlueprint else { return }
        // Use the current viewport center if available, otherwise center of blueprint
        let location: CGPoint
        if let viewport = viewportState {
            location = viewport.centerPoint
        } else {
            // Default to center (assuming normalized coordinates 0.5, 0.5)
            location = CGPoint(x: 0.5, y: 0.5)
        }
        taskPinManager.pendingPinLocation = location
        pendingPinLocation = location
        presentedSheet = .addTask
    }
    
    // MARK: - New Pin Placement Flow
    
    /// Begin interactive pin placement. A pin indicator appears at the viewport centre that the user can drag to adjust position.
    func startPinPlacement() {
        guard let _ = currentBlueprint else { return }

        // Enter creation mode without pre-setting location; the view will place
        // the indicator at the visible canvas centre by default.
        taskPinManager.enterPinCreationMode()
        taskPinManager.pendingPinLocation = nil
        pendingPinLocation = nil
    }

    /// Finalise the pin placement and move straight to the task creation sheet.
    func confirmPinPlacement() {
        guard showingPinCreation, pendingPinLocation != nil else { return }
        presentedSheet = .addTask
    }
    
    // MARK: - Alignment Pin Management
    func toggleAlignmentMode() {
        isAlignmentMode.toggle()
        // Ensure regular pin creation mode is disabled when entering alignment mode
        if isAlignmentMode {
            exitPinCreationMode()
        }
    }
    
    func updateAlignmentPinLocation(pinId: UUID, location: CGPoint, containerSize: CGSize) {
        let normalised = CGPoint(x: location.x / containerSize.width, y: location.y / containerSize.height)
        guard let currentBlueprint = currentBlueprint else { return }
        alignmentPinManager.updatePin(id: pinId, point: normalised, layerId: currentBlueprint.id)
    }
} 