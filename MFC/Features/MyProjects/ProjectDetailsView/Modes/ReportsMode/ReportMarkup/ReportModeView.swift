import SwiftUI
import PDFKit

/// Main view for report mode that combines vertical markup toolbar and horizontal PDF markup toolbar
struct ReportModeView: View {
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    
    // MARK: - State
    @State private var selectedReportTool: ReportMarkupTool = .pin
    @State private var selectedPDFTool: PDFMarkupTool = .pen
    @State private var selectedColor: Color = .blue
    @State private var strokeWidth: CGFloat = 2.0
    @State private var isDrawingEnabled: Bool = false // Initially disabled until Progress tapped
    @State private var verticalToolbarOffset: CGSize = .zero
    @State private var bottomToolbarOffset: CGSize = .zero
    @State private var verticalBarIsVertical: Bool = true
    @State private var bottomBarIsVertical: Bool = false
    @State private var verticalToolbarSize: CGSize = .zero
    @State private var bottomToolbarSize: CGSize = .zero
    
    // Annotation management
    // Holds annotations for the currently-active blueprint so that the overlay can bind directly.
    @State private var reportAnnotations: [ReportAnnotation] = []
    @State private var pdfAnnotations: [MarkupAnnotation] = []

    // NEW: In-memory draft store for the whole report session → { pageId : [ annotations ] }
    @State private var pageDrafts: [UUID: [ReportAnnotation]] = [:]

    // Track the blueprint that was active when annotations array was last mutated. This lets
    // us persist/restore drafts when users switch pages.
    @State private var currentPageId: UUID? = nil

    // Pages that belong to the current report scope (chosen from the picker)
    @State private var selectedBlueprintIds: Set<UUID> = []
    @State private var selectedAnnotation: ReportAnnotation?
    
    // Undo/Redo stacks
    @State private var undoStack: [AnnotationState] = []
    @State private var redoStack: [AnnotationState] = []
    
    // Toolbar interaction state
    @State private var isDraggingToolbar: Bool = false
    
    // NEW: controls visibility of toolbars
    @State private var showToolbars: Bool = false
    
    // Page picker sheet state
    @State private var showPagePicker: Bool = false

    // Draft review sheet presentation
    @State private var showDraftReview: Bool = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Unified overlay handles drawing, rendering and interaction for annotations
                ReportAnnotationOverlay(
                    annotations: $reportAnnotations,
                    selectedTool: $selectedReportTool,
                    selectedColor: $selectedColor,
                    strokeWidth: $strokeWidth,
                    isDrawingEnabled: $isDrawingEnabled,
                    selectedAnnotation: $selectedAnnotation,
                    onAnnotationTapped: { annotation in
                        selectedAnnotation = annotation
                        isDrawingEnabled = false // Enter selection mode automatically
                    },
                    onAnnotationUpdated: { updated in
                        if let idx = reportAnnotations.firstIndex(where: { $0.id == updated.id }) {
                            reportAnnotations[idx] = updated
                        }
                    },
                    onAnnotationCreated: { newAnno in
                        var withBlueprint = newAnno
                        withBlueprint.blueprintId = detailsViewModel.currentBlueprint?.id
                        reportAnnotations.append(withBlueprint)
                    }
                )
                .allowsHitTesting(!isDraggingToolbar)
                
                // Show mark-up UI only when Progress has been chosen
                if showToolbars {
                    // --- Vertical markup toolbar ---
                    VerticalMarkupToolbar(
                        selectedTool: $selectedReportTool,
                        selectedColor: $selectedColor,
                        strokeWidth: $strokeWidth,
                        isDrawingEnabled: $isDrawingEnabled,
                        isVerticalLayout: $verticalBarIsVertical,
                        maxHeight: nil,
                        onUndo: performUndo,
                        onRedo: performRedo,
                        onClear: clearAnnotations,
                        onDragChanged: { value in
                            isDraggingToolbar = true
                            verticalToolbarOffset = value.translation
                        },
                        onDragEnded: {
                            isDraggingToolbar = false
                            verticalToolbarOffset = .zero
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, geometry.safeAreaInsets.trailing + 16)
                    .padding(.bottom, geometry.safeAreaInsets.bottom + 56 + 16)
                    .offset(x: verticalToolbarOffset.width, y: verticalToolbarOffset.height)
                    .onPreferenceChange(ToolbarSizePreferenceKey.self) { size in
                        verticalToolbarSize = size
                    }

                    // Floating Review button (appears when there is at least one annotation in any draft)
                    if hasAnyAnnotations {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Button {
                                    showDraftReview = true
                                } label: {
                                    Image(systemName: "list.bullet.rectangle")
                                        .font(.system(size: 24, weight: .bold))
                                        .frame(width: 56, height: 56)
                                        .background(Circle().fill(Color.accentColor))
                                        .foregroundColor(.white)
                                        .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                                }
                                // Place FAB above the draft toolbar
                                .padding(.bottom, 86)
                                .padding(.trailing, 16)
                                .zIndex(101)
                            }
                        }
                        .transition(.scale.combined(with: .opacity))
                        .allowsHitTesting(true)
                    }
                }

                // Bottom-left mode selector buttons (report types)
                if !showToolbars {
                    VStack {
                        Spacer()
                        HStack {
                            VStack(alignment: .leading, spacing: 12) {
                                progressButton
                                disabledButton(title: "Inspection")
                                disabledButton(title: "Safety")
                            }
                            Spacer()
                        }
                        .padding(.leading, geometry.safeAreaInsets.leading + 20)
                        .padding(.bottom, geometry.safeAreaInsets.bottom + 24)
                    }
                    .transition(.move(edge: .leading))
                    .ignoresSafeArea()
                }

                // Top-left Back button when in Progress mode
                if showToolbars {
                    VStack {
                        HStack {
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    showToolbars = false
                                    isDrawingEnabled = false
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.accentColor)
                                    .padding(4)
                            }
                            .buttonStyle(.plain)
                            Spacer()
                        }
                        Spacer()
                    }
                    // Position back arrow just below the top toolbar
                    .padding(.top, geometry.safeAreaInsets.top + 88)
                    .transition(.move(edge: .leading))
                }

                // Page picker overlay with backdrop
                if showPagePicker {
                    Color.black.opacity(0.25)
                        .ignoresSafeArea()
                        .onTapGesture { withAnimation { showPagePicker = false } }
                        .transition(.opacity)
                        .zIndex(99)

                    ReportPagePickerView(isPresented: $showPagePicker, selectedIds: $selectedBlueprintIds)
                        .environmentObject(detailsViewModel)
                        .transition(.move(edge: .bottom))
                        .zIndex(100)
                }

                // Success banner overlay – appears on top of everything
                confirmationBanner
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isDrawingEnabled)
        .sheet(item: $selectedAnnotation, onDismiss: { selectedAnnotation = nil }) { annotation in
            if let binding = binding(for: annotation) {
                ReportAnnotationEditorSheet(annotation: binding) {
                    // Delete callback – remove from annotations array & clear selection
                    reportAnnotations.removeAll { $0.id == annotation.id }
                    selectedAnnotation = nil
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if showToolbars {
                TopReportToolbar(
                    selectedColor: $selectedColor,
                    strokeWidth: $strokeWidth,
                    isDrawingEnabled: $isDrawingEnabled,
                    undoAction: performUndo,
                    redoAction: performRedo
                )
                // Position toolbar just below the native navigation bar (~44 pt)
                .padding(.top, 38)
                .zIndex(100)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom) {
            if showToolbars {
                BottomDraftToolbar(
                    onNewDraft: { /* TODO: hook */ },
                    onShowPages: { withAnimation(.spring()) { showPagePicker.toggle() } }
                )
                .transition(.move(edge: .bottom))
            }
        }
        // Keep native navigation bar visible so the top draft toolbar sits directly below it
        .navigationBarHidden(false)
    }
    
    // MARK: - Annotation Creation
    private func createAnnotation(tool: ReportMarkupTool, start: CGPoint, end: CGPoint, distance: CGFloat) {
        // Save current state for undo
        saveCurrentState()
        
        var annotation = ReportAnnotation(
            tool: tool,
            startPoint: start,
            color: selectedColor,
            strokeWidth: strokeWidth,
            blueprintId: detailsViewModel.currentBlueprint?.id
        )
        
        switch tool {
        case .pin:
            if distance < 10 {
                // Single tap for pin
                annotation.endPoint = nil
            } else {
                return // Don't create pin if dragged too far
            }
            
        case .line, .doubleLine, .arrow:
            annotation.endPoint = end
            
        case .square, .circle:
            annotation.endPoint = end
            
        case .freehand:
            // For freehand, we would collect multiple points during the drag
            // For now, just create a line
            annotation.endPoint = end
            
        case .text:
            annotation.endPoint = nil
            annotation.text = "Text"
            
        case .measure:
            annotation.endPoint = end
            // Calculate distance/measurement
            let actualDistance = hypot(
                (end.x - start.x) * 1000, // Assuming some scale factor
                (end.y - start.y) * 1000
            )
            annotation.text = String(format: "%.1f units", actualDistance)
        }
        
        reportAnnotations.append(annotation)
        // Keep drafts map in sync
        if let pageId = currentPageId {
            pageDrafts[pageId] = reportAnnotations
        }
        redoStack.removeAll() // Clear redo stack when new action is performed
    }
    
    // MARK: - Annotation Rendering
    @ViewBuilder
    private func annotationShape(_ annotation: ReportAnnotation, in size: CGSize) -> some View {
        let startPoint = denormalize(annotation.startPoint, in: size)
        
        switch annotation.tool {
        case .pin:
            Circle()
                .fill(annotation.color)
                .frame(width: 12, height: 12)
                .position(startPoint)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                        .frame(width: 12, height: 12)
                        .position(startPoint)
                )
                
        case .line:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                Path { path in
                    path.move(to: startPoint)
                    path.addLine(to: end)
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
            }
            
        case .doubleLine:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                let offset = calculatePerpendicularOffset(from: startPoint, to: end, distance: 4)
                
                ForEach([-1, 1], id: \.self) { multiplier in
                    Path { path in
                        path.move(to: CGPoint(
                            x: startPoint.x + offset.dx * CGFloat(multiplier),
                            y: startPoint.y + offset.dy * CGFloat(multiplier)
                        ))
                        path.addLine(to: CGPoint(
                            x: end.x + offset.dx * CGFloat(multiplier),
                            y: end.y + offset.dy * CGFloat(multiplier)
                        ))
                    }
                    .stroke(annotation.color, lineWidth: annotation.strokeWidth)
                }
            }
            
        case .square:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                let rect = CGRect(
                    x: min(startPoint.x, end.x),
                    y: min(startPoint.y, end.y),
                    width: abs(end.x - startPoint.x),
                    height: abs(end.y - startPoint.y)
                )
                Path { path in
                    path.addRect(rect)
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
            }
            
        case .circle:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                let radius = hypot(end.x - startPoint.x, end.y - startPoint.y)
                Path { path in
                    path.addEllipse(in: CGRect(
                        x: startPoint.x - radius,
                        y: startPoint.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    ))
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
            }
            
        case .arrow:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                Path { path in
                    path.move(to: startPoint)
                    path.addLine(to: end)
                    
                    // Add arrowhead
                    let arrowLength: CGFloat = 15
                    let arrowAngle: CGFloat = 0.5
                    let lineAngle = atan2(end.y - startPoint.y, end.x - startPoint.x)
                    
                    let arrowPoint1 = CGPoint(
                        x: end.x - arrowLength * cos(lineAngle - arrowAngle),
                        y: end.y - arrowLength * sin(lineAngle - arrowAngle)
                    )
                    let arrowPoint2 = CGPoint(
                        x: end.x - arrowLength * cos(lineAngle + arrowAngle),
                        y: end.y - arrowLength * sin(lineAngle + arrowAngle)
                    )
                    
                    path.move(to: end)
                    path.addLine(to: arrowPoint1)
                    path.move(to: end)
                    path.addLine(to: arrowPoint2)
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
            }
            
        case .freehand:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                Path { path in
                    path.move(to: startPoint)
                    path.addLine(to: end)
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
            }
            
        case .text:
            Text(annotation.text)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(annotation.color)
                .position(startPoint)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.8))
                        .padding(-4)
                )
                
        case .measure:
            if let endPoint = annotation.endPoint {
                let end = denormalize(endPoint, in: size)
                Path { path in
                    path.move(to: startPoint)
                    path.addLine(to: end)
                }
                .stroke(annotation.color, lineWidth: annotation.strokeWidth)
                
                // Add measurement text
                let midPoint = CGPoint(
                    x: (startPoint.x + end.x) / 2,
                    y: (startPoint.y + end.y) / 2
                )
                
                Text(annotation.text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(annotation.color)
                    .position(midPoint)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white.opacity(0.8))
                            .padding(-2)
                    )
            }
        }
    }
    
    // MARK: - Helper Functions
    private func denormalize(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }
    
    private func normalize(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: max(0, min(1, point.x / size.width)), y: max(0, min(1, point.y / size.height)))
    }
    
    private func calculatePerpendicularOffset(from start: CGPoint, to end: CGPoint, distance: CGFloat) -> CGVector {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = hypot(dx, dy)
        
        if length == 0 {
            return CGVector(dx: 0, dy: distance)
        }
        
        let unitX = -dy / length
        let unitY = dx / length
        
        return CGVector(dx: unitX * distance, dy: unitY * distance)
    }
    
    // Helper to clamp offsets inside screen bounds
    private func clampedOffset(current: CGSize, translation: CGSize, in geometry: GeometryProxy, toolbarSize: CGSize, insets: EdgeInsets) -> CGSize {
        let fullSize = geometry.size
        let newX = current.width + translation.width
        let newY = current.height + translation.height

        let halfW = toolbarSize.width / 2
        let halfH = toolbarSize.height / 2

        let minX = -fullSize.width/2 + halfW + insets.leading
        let maxX = fullSize.width/2 - halfW + insets.trailing
        let minY = -fullSize.height/2 + halfH + insets.top
        let maxY = fullSize.height/2 - halfH + insets.bottom

        return CGSize(width: min(max(newX, minX), maxX), height: min(max(newY, minY), maxY))
    }
    
    // MARK: - Undo/Redo Management
    private struct AnnotationState {
        let reportAnnotations: [ReportAnnotation]
        let pdfAnnotations: [MarkupAnnotation]
    }
    
    private func saveCurrentState() {
        let state = AnnotationState(
            reportAnnotations: reportAnnotations,
            pdfAnnotations: pdfAnnotations
        )
        undoStack.append(state)
        
        // Limit undo stack size
        if undoStack.count > 50 {
            undoStack.removeFirst()
        }
    }
    
    private func performUndo() {
        guard let lastState = undoStack.popLast() else { return }
        
        // Save current state to redo stack
        let currentState = AnnotationState(
            reportAnnotations: reportAnnotations,
            pdfAnnotations: pdfAnnotations
        )
        redoStack.append(currentState)
        
        // Restore last state
        reportAnnotations = lastState.reportAnnotations
        pdfAnnotations = lastState.pdfAnnotations
    }
    
    private func performRedo() {
        guard let nextState = redoStack.popLast() else { return }
        
        // Save current state to undo stack
        saveCurrentState()
        
        // Restore next state
        reportAnnotations = nextState.reportAnnotations
        pdfAnnotations = nextState.pdfAnnotations
    }
    
    private func clearAnnotations() {
        saveCurrentState()
        reportAnnotations.removeAll()
        pdfAnnotations.removeAll()
        redoStack.removeAll()
    }
    
    private func setupInitialState() {
        // Initialize with default values
        selectedColor = selectedReportTool.defaultColor
        strokeWidth = selectedReportTool.strokeWidth
    }
    
    // MARK: – Bottom-left Buttons
    private var progressButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                showToolbars.toggle()
                isDrawingEnabled = showToolbars
            }
        } label: {
            Text("Progress")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(showToolbars ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(showToolbars ? Color.accentColor : Color(.systemBackground).opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }

    private func disabledButton(title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.secondary)
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemBackground).opacity(0.6))
            )
            .opacity(0.5)
    }

    // MARK: - Helpers
    private var allAnnotations: [ReportAnnotation] {
        var anns: [ReportAnnotation] = reportAnnotations
        for (_, value) in pageDrafts { anns.append(contentsOf: value) }
        return anns
    }

    private var hasAnyAnnotations: Bool { !allAnnotations.isEmpty }

    private func binding(for annotation: ReportAnnotation) -> Binding<ReportAnnotation>? {
        if let idx = reportAnnotations.firstIndex(where: { $0.id == annotation.id }) {
            return $reportAnnotations[idx]
        }
        // Attempt lookup in other page drafts (needed when editing from review sheet)
        for (pageId, list) in pageDrafts {
            if let innerIdx = list.firstIndex(where: { $0.id == annotation.id }) {
                // Return binding via dictionary mutation – convert dictionary binding trick
                return Binding(
                    get: { pageDrafts[pageId]![innerIdx] },
                    set: { pageDrafts[pageId]![innerIdx] = $0 }
                )
            }
        }
        return nil
    }

    // Temporary confirmation banner on submission (QA requirement)
    @State private var showConfirmationBanner: Bool = false
    private func showTempSubmissionConfirmation() {
        showDraftReview = false
        withAnimation { showConfirmationBanner = true }
        // Auto-hide after 2 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { showConfirmationBanner = false }
        }
    }

    // Overlay banner
    @ViewBuilder private var confirmationBanner: some View {
        if showConfirmationBanner {
            VStack {
                HStack {
                    Spacer()
                    Text("Report submitted!")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.green.opacity(0.9)))
                        .foregroundColor(.white)
                    Spacer()
                }
                Spacer()
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

// MARK: – Top Toolbar
#if false
private struct TopReportToolbar: View {
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool
    let undoAction: () -> Void
    let redoAction: () -> Void

    @State private var showingColorPicker = false
    @State private var showingStrokePicker = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button(action: undoAction) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(PlainButtonStyle())

                Button(action: redoAction) {
                    Image(systemName: "arrow.uturn.forward")
                }
                .buttonStyle(PlainButtonStyle())

                // Color picker toggle
                Button {
                    withAnimation { showingColorPicker.toggle(); showingStrokePicker = false }
                } label: {
                    Circle()
                        .fill(selectedColor)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle().stroke(Color.primary.opacity(0.3), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                // Stroke picker toggle (long press on color)
                Button {
                    withAnimation { showingStrokePicker.toggle(); showingColorPicker = false }
                } label: {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.primary)
                        .frame(width: 24, height: strokeWidth)
                }
                .buttonStyle(.plain)

                // Drawing / Hand tool toggle
                Button {
                    withAnimation { isDrawingEnabled.toggle() }
                } label: {
                    Image(systemName: isDrawingEnabled ? "hand.draw" : "hand.point.up.left")
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 0))

            if showingColorPicker {
                colorPicker
            } else if showingStrokePicker {
                strokePicker
            }
        }
    }

    private var colorPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(MarkupColorPalette.colors.enumerated()), id: \.offset) { _, color in
                    Circle()
                        .fill(color)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .onTapGesture {
                            selectedColor = color
                            showingColorPicker = false
                        }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }

    private var strokePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(MarkupStrokeWidth.options.enumerated()), id: \.offset) { _, width in
                    RoundedRectangle(cornerRadius: width / 2)
                        .fill(Color.primary)
                        .frame(width: 28, height: width)
                        .onTapGesture {
                            strokeWidth = width
                            showingStrokePicker = false
                        }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }
}
#endif

// MARK: – Bottom Draft Toolbar
#if false
private struct BottomDraftToolbar: View {
    var onNewDraft: () -> Void
    var onShowPages: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // Draft selector (placeholder)
            Button { } label: {
                HStack {
                    Text("Draft 1")
                    Image(systemName: "chevron.down")
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(.systemBackground).opacity(0.9)))
            }
            .buttonStyle(.plain)

            Button("New Draft", action: onNewDraft)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor))
                .foregroundColor(.white)

            Spacer()

            Button(action: onShowPages) {
                Image(systemName: "square.grid.2x2")
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(.systemBackground).opacity(0.9)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }
}
#endif

// MARK: - Preview
// Preview removed to avoid compile-time dependency on non-trivial initializers

// MARK: – Page Picker Overlay
private struct ReportPagePickerView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    @Binding var isPresented: Bool
    @Binding var selectedIds: Set<UUID>

    // Note: selection is driven by the binding passed in from the parent view.

    // Layout constants
    private let cardWidth: CGFloat = 120
    private let cardHeight: CGFloat = 80
    private let cornerRadius: CGFloat = 8
    private let spacing: CGFloat = 16

    // Thumbnail cache
    @State private var thumbnails: [UUID: Image] = [:]
    @State private var loadingIds: Set<UUID> = []

    private let blueprintService = BlueprintService()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Select Pages")
                    .font(.headline)
                Spacer()
                Button("Done") { withAnimation { isPresented = false } }
                    .font(.subheadline.bold())
            }
            .padding()
            .background(.ultraThinMaterial)

            if viewModel.blueprints.isEmpty {
                ContentUnavailableView("No Pages", systemImage: "square.stack.3d.up.slash")
                    .padding(40)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(cardWidth), spacing: spacing), count: 3), spacing: spacing) {
                        ForEach(viewModel.blueprints) { bp in
                            VStack(spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    ZStack {
                                        if let img = thumbnails[bp.id] {
                                            img
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: cardWidth, height: cardHeight)
                                                .clipped()
                                        } else {
                                            Color.secondary.opacity(0.1)
                                        }
                                    }
                                    .frame(width: cardWidth, height: cardHeight)
                                    .cornerRadius(cornerRadius)
                                    if selectedIds.contains(bp.id) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.accentColor)
                                            .padding(4)
                                    }
                                }
                                Text(bp.displayName)
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: cardWidth)
                            }
                            .onTapGesture {
                                if selectedIds.contains(bp.id) {
                                    selectedIds.remove(bp.id)
                                } else {
                                    selectedIds.insert(bp.id)
                                }
                            }
                            .task { await loadThumbnail(for: bp) }
                        }
                    }
                    .padding()
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Thumbnail helper
    private func loadThumbnail(for bp: Blueprint) async {
        guard thumbnails[bp.id] == nil, !loadingIds.contains(bp.id) else { return }
        loadingIds.insert(bp.id)
        defer { loadingIds.remove(bp.id) }
        do {
            let url = try await blueprintService.getCachedFileURL(for: bp)
            if bp.isPDF {
                if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                    let imgSize = CGSize(width: 256, height: 256)
                    let uiImg = page.thumbnail(of: imgSize, for: .cropBox)
                    await MainActor.run { thumbnails[bp.id] = Image(uiImage: uiImg) }
                }
            } else {
                let data: Data
                if url.isFileURL {
                    data = try Data(contentsOf: url)
                } else {
                    let (remote, _) = try await URLSession.shared.data(from: url)
                    data = remote
                }
                if let ui = UIImage(data: data) {
                    await MainActor.run { thumbnails[bp.id] = Image(uiImage: ui) }
                }
            }
        } catch {
            // ignore errors, fallback color already displayed
        }
    }
} 