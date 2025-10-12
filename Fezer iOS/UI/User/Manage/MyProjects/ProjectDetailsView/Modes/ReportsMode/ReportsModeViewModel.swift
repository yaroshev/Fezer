import SwiftUI

/// ViewModel for ReportsModeView, managing all state and business logic for the Reports interaction mode.
public final class ReportsModeViewModel: ObservableObject {
    // MARK: - Published UI State
    @Published var showNewReportSheet: Bool = false
    @Published var showReportsListSheet: Bool = false
    @Published var showDraftOrPagePicker: Bool = false

    // Toast
    @Published var showSuccessToast: Bool = false
    func triggerSuccessToast() {
        showSuccessToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.showSuccessToast = false
        }
    }
    
    // MARK: - Interaction Mode
    /// Centralised interaction state controlling gesture routing and PK canvas lifecycle.
    enum InteractionMode {
        case idle
        case drawing(ShapeToolType)
        case editing
        case freehand
    }

    @Published var mode: InteractionMode = .idle

    // MARK: - Mark Up Mode (legacy flag – still drives overlay visibility)
    /// Indicates whether the Mark-Up (annotation) mode is currently active.
    @Published var isMarkUpModeActive: Bool = false

    // MARK: - Toolbar UI State
    // Shapes (vertical) toolbar collapsed?
    @Published var shapesCollapsed: Bool = false
    // Controls (horizontal) toolbar collapsed?
    @Published var controlsCollapsed: Bool = false

    // Offsets for user-drag repositioning (now CGPoint for free movement)
    @Published var shapesOffset: CGPoint = CGPoint(x: 8, y: 8) // vertical toolbar
    @Published var controlsOffset: CGPoint = CGPoint(x: 8, y: 0) // horizontal toolbar, y=0 for bottom alignment

    // Track which control is expanded in the horizontal toolbar
    @Published var expandedControl: ShapeControlType? = nil

    enum ShapeControlType {
        case border, fill, opacity
    }

    /// Toggles Mark-Up mode on/off. When turning off, any transient UI related
    /// to mark-up should be dismissed automatically by views observing this
    /// state.
    func toggleMarkUpMode() {
        withAnimation {
            isMarkUpModeActive.toggle()
            if !isMarkUpModeActive {
                // When markup is turned off we reset interaction state
                mode = .idle
                selectedShapeTool = nil
            }
        }
    }

    // Resets toolbars to their default expanded state and positions
    func resetToolbars() {
        withAnimation {
            shapesCollapsed = false
            controlsCollapsed = false
            shapesOffset = CGPoint(x: 8, y: 8)
            controlsOffset = CGPoint(x: 8, y: 0)
        }
    }

    // MARK: - Shape Tool Selection
    /// All drawable shape types. Extend as needed.
    enum ShapeToolType: String, CaseIterable, Codable {
        case pin, line, equal, square, circle, freehand, arrow, text, measure
    }

    /// Currently selected tool ready for multi-instance drawing. `nil` means no tool selected.
    @Published var selectedShapeTool: ShapeToolType? = nil

    /// Selects / toggles a shape tool. Activates Mark-Up mode and auto-creates draft if needed.
    func select(shapeTool: ShapeToolType, projectId: UUID) {
        if selectedShapeTool == shapeTool {
            // Toggle off → go idle
            selectedShapeTool = nil
            mode = .idle
            return
        }
        selectedShapeTool = shapeTool
        // Ensure Mark-Up mode is on
        if !isMarkUpModeActive { toggleMarkUpMode() }
        // Switch interaction mode
        mode = (shapeTool == .freehand) ? .freehand : .drawing(shapeTool)
        // Ensure a draft exists – delegated to DraftManager
        DraftManager.shared.ensureDraftExists(for: projectId)
    }

    // MARK: - Actions
    /// Handles the Mark Up button tap. Extend with real logic as needed.
    func handleMarkUpTapped() {
        toggleMarkUpMode()
    }
    
    /// Handles the Create New Report button tap. Opens the Create Report sheet.
    func handleCreateNewReportTapped() {
        showNewReportSheet = true
    }

    func handlePageDraftSwitcherTapped(projectId: UUID) {
        // If no draft yet but at least one exists, or create flow needed, open picker.
        showDraftOrPagePicker = true
    }

    // MARK: - Annotation Sheet
    @Published var activeAnnotation: AnnotationModel? = nil

    init() {
        NotificationCenter.default.addObserver(forName: NotificationNames.openAnnotation, object: nil, queue: .main) { [weak self] note in
            if let userInfo = note.userInfo, let model = userInfo["annotation"] as? AnnotationModel {
                self?.activeAnnotation = model
            }
        }
    }
} 
