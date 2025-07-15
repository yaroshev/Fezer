import SwiftUI

/// Main view for report mode that combines vertical markup toolbar and horizontal PDF markup toolbar
struct ReportModeView: View {
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    
    // MARK: - State
    @State private var selectedReportTool: ReportMarkupTool = .pin
    @State private var selectedPDFTool: PDFMarkupTool = .pen
    @State private var selectedColor: Color = .blue
    @State private var strokeWidth: CGFloat = 2.0
    @State private var isDrawingEnabled: Bool = true
    @State private var verticalToolbarOffset: CGSize = .zero
    @State private var bottomToolbarOffset: CGSize = .zero
    @State private var verticalBarIsVertical: Bool = true
    @State private var bottomBarIsVertical: Bool = false
    @State private var verticalToolbarSize: CGSize = .zero
    @State private var bottomToolbarSize: CGSize = .zero
    @State private var verticalDragTranslation: CGSize = .zero
    @State private var bottomDragTranslation: CGSize = .zero
    @State private var verticalBarPositioned = false
    @State private var bottomBarPositioned = false

    // Helper to clamp offsets inside screen bounds
    private func clampedOffset(current: CGSize, translation: CGSize, in geometry: GeometryProxy, toolbarSize: CGSize, insets: EdgeInsets) -> CGSize {
        let fullSize = geometry.size
        let newX = current.width + translation.width
        let newY = current.height + translation.height

        let halfW = toolbarSize.width / 2
        let halfH = toolbarSize.height / 2

        let minX = -fullSize.width/2 + halfW + insets.leading
        let maxX = fullSize.width/2 - halfW - insets.trailing
        let minY = -fullSize.height/2 + halfH + insets.top
        let maxY = fullSize.height/2 - halfH - insets.bottom

        return CGSize(width: min(max(newX, minX), maxX), height: min(max(newY, minY), maxY))
    }

    // Annotation management
    @State private var reportAnnotations: [ReportAnnotation] = []
    @State private var pdfAnnotations: [MarkupAnnotation] = []
    @State private var selectedAnnotation: ReportAnnotation?
    
    // Undo/Redo stacks
    @State private var undoStack: [AnnotationState] = []
    @State private var redoStack: [AnnotationState] = []
    
    // Drawing state
    @GestureState private var dragStart: CGPoint? = nil
    @GestureState private var dragCurrent: CGPoint? = nil
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Main content area
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        isDrawingEnabled ? drawingGesture(in: geometry) : nil
                    )
                
                // Render existing annotations
                ForEach(reportAnnotations) { annotation in
                    annotationShape(annotation, in: geometry.size)
                        .onTapGesture {
                            if !isDrawingEnabled {
                                selectedAnnotation = annotation
                            }
                        }
                }
                
                // Preview while drawing
                if let start = dragStart, let current = dragCurrent {
                    annotationPreview(
                        tool: selectedReportTool,
                        start: start,
                        end: current,
                        color: selectedColor,
                        strokeWidth: strokeWidth
                    )
                }
                
                // Vertical markup toolbar (right side)
                VerticalMarkupToolbar(
                    selectedTool: $selectedReportTool,
                    selectedColor: $selectedColor,
                    strokeWidth: $strokeWidth,
                    isDrawingEnabled: $isDrawingEnabled,
                    isVerticalLayout: $verticalBarIsVertical,
                    maxHeight: geometry.size.height - (geometry.safeAreaInsets.top + 44) - (geometry.safeAreaInsets.bottom + 100),
                    onUndo: performUndo,
                    onRedo: performRedo,
                    onClear: clearAllAnnotations,
                    onDragChanged: { _ in }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, geometry.safeAreaInsets.trailing + 8)
                .padding(.bottom, geometry.safeAreaInsets.bottom + 56 + 16) // FAB diameter + padding
                .offset(x: verticalToolbarOffset.width + verticalDragTranslation.width,
                        y: verticalToolbarOffset.height + verticalDragTranslation.height)
                .onPreferenceChange(ToolbarSizePreferenceKey.self) { size in
                    // Keep size for clamping during drag but don't reposition automatically
                    verticalToolbarSize = size
                }
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            let safe = geometry.safeAreaInsets
                            let insets = EdgeInsets(top: safe.top + 44, leading: 8, bottom: safe.bottom + 100, trailing: 8)
                            verticalDragTranslation = clampedOffset(current: .zero,
                                                                   translation: value.translation,
                                                                   in: geometry,
                                                                   toolbarSize: verticalToolbarSize,
                                                                   insets: insets)
                        }
                        .onEnded { value in
                            let safe = geometry.safeAreaInsets
                            let insets = EdgeInsets(top: safe.top + 44, leading: 8, bottom: safe.bottom + 100, trailing: 8)
                            verticalToolbarOffset = clampedOffset(current: verticalToolbarOffset,
                                                                  translation: value.translation,
                                                                  in: geometry,
                                                                  toolbarSize: verticalToolbarSize,
                                                                  insets: insets)
                            verticalDragTranslation = .zero
                        }
                )
                
                // Horizontal PDF markup toolbar (bottom)
                VStack {
                    Spacer()
                    
                    let fabDiameter: CGFloat = 56
                    let fabTrailing: CGFloat = 16
                    // Shorten bar width by an extra 10 pt (total 20 pt reduction) and reserve full padding on both ends
                    let extraShortening: CGFloat = 20
                    let maxBarWidth = geometry.size.width - (geometry.safeAreaInsets.trailing + fabDiameter + fabTrailing + 8 + extraShortening)
                    PDFMarkupToolbar(
                        selectedTool: $selectedPDFTool,
                        selectedColor: $selectedColor,
                        strokeWidth: $strokeWidth,
                        isVerticalLayout: $bottomBarIsVertical,
                        maxWidth: maxBarWidth
                    )
                    .offset(x: bottomToolbarOffset.width + bottomDragTranslation.width, y: bottomToolbarOffset.height + bottomDragTranslation.height)
                    .onPreferenceChange(ToolbarSizePreferenceKey.self) { bottomToolbarSize = $0
                        if !bottomBarPositioned {
                            let fabDiameter: CGFloat = 56
                            let fabTrailing: CGFloat = 16
                            let leadingPadding: CGFloat = 8

                            // Absolute X coordinates using top-left origin
                            let leftScreenEdge: CGFloat = geometry.safeAreaInsets.leading + leadingPadding
                            let fabLeftEdge: CGFloat = geometry.size.width - (geometry.safeAreaInsets.trailing + fabDiameter + fabTrailing)

                            // Desired center X for the toolbar (top-left origin)
                            let desiredCenterX = (leftScreenEdge + fabLeftEdge) / 2

                            // Convert to offset from geometry center (since ZStack places child at center by default)
                            let offsetX = desiredCenterX - geometry.size.width / 2

                            bottomToolbarOffset = CGSize(width: offsetX, height: 0)
                            bottomBarPositioned = true
                        }
                    }
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                let safe = geometry.safeAreaInsets
                                let insets = EdgeInsets(top: 8, leading: 8, bottom: safe.bottom + 8, trailing: safe.trailing + 100)
                                bottomDragTranslation = clampedOffset(current: .zero, translation: value.translation, in: geometry, toolbarSize: bottomToolbarSize, insets: insets)
                            }
                            .onEnded { value in
                                let safe = geometry.safeAreaInsets
                                let insets = EdgeInsets(top: 8, leading: 8, bottom: safe.bottom + 8, trailing: safe.trailing + 100)
                                bottomToolbarOffset = clampedOffset(current: bottomToolbarOffset, translation: value.translation, in: geometry, toolbarSize: bottomToolbarSize, insets: insets)
                                bottomDragTranslation = .zero
                            }
                    )
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isDrawingEnabled)
        .onAppear {
            setupInitialState()
        }
        // Ensure toolbars always stay inside the visible bounds when their layout changes
        // (Temporarily removed due to scope issues)
        /*
        .onChange(of: verticalBarIsVertical) { _ in
            let safe = geometry.safeAreaInsets
            let insets = EdgeInsets(top: safe.top + 44, leading: 8, bottom: safe.bottom + 100, trailing: 8)
            verticalToolbarOffset = clampedOffset(current: verticalToolbarOffset, translation: .zero, in: geometry, toolbarSize: verticalToolbarSize, insets: insets)
        }
        .onChange(of: verticalToolbarSize) { _ in
            let safe = geometry.safeAreaInsets
            let insets = EdgeInsets(top: safe.top + 44, leading: 8, bottom: safe.bottom + 100, trailing: 8)
            verticalToolbarOffset = clampedOffset(current: verticalToolbarOffset, translation: .zero, in: geometry, toolbarSize: verticalToolbarSize, insets: insets)
        }
        .onChange(of: bottomBarIsVertical) { _ in
            let safe = geometry.safeAreaInsets
            let insets = EdgeInsets(top: 8, leading: 8, bottom: safe.bottom + 8, trailing: safe.trailing + 100)
            bottomToolbarOffset = clampedOffset(current: bottomToolbarOffset, translation: .zero, in: geometry, toolbarSize: bottomToolbarSize, insets: insets)
        }
        .onChange(of: bottomToolbarSize) { _ in
            let safe = geometry.safeAreaInsets
            let insets = EdgeInsets(top: 8, leading: 8, bottom: safe.bottom + 8, trailing: safe.trailing + 100)
            bottomToolbarOffset = clampedOffset(current: bottomToolbarOffset, translation: .zero, in: geometry, toolbarSize: bottomToolbarSize, insets: insets)
        }
        */
    }
    
    // MARK: - Drawing Gesture
    private func drawingGesture(in geometry: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragStart) { value, state, _ in
                if state == nil {
                    state = value.startLocation
                }
            }
            .updating($dragCurrent) { value, state, _ in
                state = value.location
            }
            .onEnded { value in
                let startLocation = value.startLocation
                let endLocation = value.location
                let distance = hypot(endLocation.x - startLocation.x, endLocation.y - startLocation.y)
                
                // Normalize coordinates
                let startNormalized = CGPoint(
                    x: startLocation.x / geometry.size.width,
                    y: startLocation.y / geometry.size.height
                )
                let endNormalized = CGPoint(
                    x: endLocation.x / geometry.size.width,
                    y: endLocation.y / geometry.size.height
                )
                
                // Create annotation based on selected tool
                createAnnotation(
                    tool: selectedReportTool,
                    start: startNormalized,
                    end: endNormalized,
                    distance: distance
                )
            }
    }
    
    // MARK: - Annotation Creation
    private func createAnnotation(tool: ReportMarkupTool, start: CGPoint, end: CGPoint, distance: CGFloat) {
        // Save current state for undo
        saveCurrentState()
        
        var annotation = ReportAnnotation(
            tool: tool,
            startPoint: start,
            color: selectedColor,
            strokeWidth: strokeWidth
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
    
    // MARK: - Annotation Preview
    @ViewBuilder
    private func annotationPreview(tool: ReportMarkupTool, start: CGPoint, end: CGPoint, color: Color, strokeWidth: CGFloat) -> some View {
        switch tool {
        case .pin:
            Circle()
                .fill(color.opacity(0.5))
                .frame(width: 12, height: 12)
                .position(start)
                
        case .line:
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            
        case .doubleLine:
            let offset = calculatePerpendicularOffset(from: start, to: end, distance: 4)
            ForEach([-1, 1], id: \.self) { multiplier in
                Path { path in
                    path.move(to: CGPoint(
                        x: start.x + offset.dx * CGFloat(multiplier),
                        y: start.y + offset.dy * CGFloat(multiplier)
                    ))
                    path.addLine(to: CGPoint(
                        x: end.x + offset.dx * CGFloat(multiplier),
                        y: end.y + offset.dy * CGFloat(multiplier)
                    ))
                }
                .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            }
            
        case .square:
            let rect = CGRect(
                x: min(start.x, end.x),
                y: min(start.y, end.y),
                width: abs(end.x - start.x),
                height: abs(end.y - start.y)
            )
            Path { path in
                path.addRect(rect)
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            
        case .circle:
            let radius = hypot(end.x - start.x, end.y - start.y)
            Path { path in
                path.addEllipse(in: CGRect(
                    x: start.x - radius,
                    y: start.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            
        case .arrow:
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            
        case .freehand:
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
            
        case .text:
            Text("Text")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(color.opacity(0.5))
                .position(start)
                
        case .measure:
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(color.opacity(0.5), style: StrokeStyle(lineWidth: strokeWidth, dash: [4]))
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
    
    private func clearAllAnnotations() {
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
}

// MARK: - Preview
#Preview {
    let mockProject = Project(name: "Preview Project")
    let mockModeManager = ModeManager()
    let viewModel = ProjectDetailsViewModel(project: mockProject, modeManager: mockModeManager)
    return ReportModeView()
        .environmentObject(viewModel)
} 