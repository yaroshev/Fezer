import SwiftUI
import Combine

/// Annotation overlay for report mode that handles annotation rendering and interaction
struct ReportAnnotationOverlay: View {
    @Binding var annotations: [ReportAnnotation]
    @Binding var selectedTool: ReportMarkupTool
    @Binding var selectedColor: Color
    @Binding var selectedOpacity: Double
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool
    @Binding var selectedAnnotation: ReportAnnotation?
    // Indicates whether the user is currently editing an existing shape (triggered via long-press).
    @Binding var isShapeEditMode: Bool
    
    let onAnnotationTapped: (ReportAnnotation) -> Void
    let onAnnotationLongPressed: (ReportAnnotation) -> Void
    let onAnnotationUpdated: (ReportAnnotation) -> Void
    let onAnnotationCreated: (ReportAnnotation) -> Void
    
    // Gesture state
    @GestureState private var dragStart: CGPoint? = nil
    @GestureState private var dragCurrent: CGPoint? = nil

    // Live-drag helpers
    @State private var activeDragId: UUID? = nil
    @State private var lastDragTranslation: CGSize = .zero
    
    @State private var contentFrame: CGRect = .zero // Tracks the on-screen frame of the blueprint/image
    @State private var previousContentSize: CGSize = .zero // For detecting zoom‐level changes
    
    var body: some View {
        GeometryReader { geometry in
            // Calculate offset so that the overlay aligns with the underlying image even when it’s panned/zoomed.
            let globalOrigin = geometry.frame(in: .global).origin
            let offsetX = contentFrame.origin.x - globalOrigin.x
            let offsetY = contentFrame.origin.y - globalOrigin.y
            let drawingSize = contentFrame.size == .zero ? geometry.size : contentFrame.size

            ZStack {
                // Drawing capture layer (transparent) – only active when drawing is enabled
                if isDrawingEnabled && !isShapeEditMode {
                    // Use a regular-priority gesture so shape tap/long-press gestures can still
                    // receive events. This fixes the issue where newly drawn shapes could not be
                    // selected or edited because the transparent capture layer consumed every
                    // interaction.
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: drawingSize.width, height: drawingSize.height)
                        .gesture(drawingGesture(in: drawingSize))
                } else {
                    Color.clear
                        .frame(width: drawingSize.width, height: drawingSize.height)
                }

                // Render existing annotations
                ForEach(annotations) { annotation in
                    annotationView(annotation, in: drawingSize)
                        // Whole-shape drag with live feedback (disabled while editing corners to avoid gesture conflicts).
                        .simultaneousGesture(
                            DragGesture()
                                .onChanged { value in
                                    // Allow whole-shape move any time drawing is disabled (hand tool).
                                    // The corner handles have `highPriorityGesture`, so they will win when the
                                    // drag starts on a handle, preventing this callback from firing in that case.
                                    guard !isDrawingEnabled else { return }

                                    if activeDragId != annotation.id {
                                        activeDragId = annotation.id
                                        lastDragTranslation = .zero
                                    }

                                    let delta = CGSize(
                                        width: value.translation.width - lastDragTranslation.width,
                                        height: value.translation.height - lastDragTranslation.height
                                    )
                                    lastDragTranslation = value.translation
                                    moveAnnotation(id: annotation.id, translation: delta, in: drawingSize)
                                }
                                .onEnded { _ in
                                    activeDragId = nil
                                    lastDragTranslation = .zero
                                }
                        )
                        .onTapGesture {
                            // Suppress sheet while actively editing a shape – otherwise
                            // the sheet pops up and blocks drag/resize interactions.
                            guard !isShapeEditMode else { return }

                            selectedAnnotation = annotation
                            onAnnotationTapped(annotation)
                        }
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.35)
                                .onEnded { _ in
                                    selectedAnnotation = annotation
                                    isDrawingEnabled = false
                                    isShapeEditMode = true
                                    onAnnotationLongPressed(annotation)
                                }
                        )
                }

                // Preview while drawing
                if let start = dragStart, let current = dragCurrent {
                    annotationPreview(
                        tool: selectedTool,
                        start: start,
                        end: current,
                        color: selectedColor.opacity(selectedOpacity),
                        strokeWidth: strokeWidth
                    )
                }
            }
            .coordinateSpace(name: "overlay")
            // Constrain the overlay to the exact image frame & align via offset
            .frame(width: drawingSize.width, height: drawingSize.height)
            .offset(x: offsetX, y: offsetY)
        }
        // Listen for viewport updates from the underlying UIKit viewer
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.blueprintViewportChanged)) { note in
            if let rect = note.userInfo?["contentFrame"] as? CGRect {
                // If the blueprint size changed we need to rescale all annotation coordinates so
                // they remain locked to the same visual position instead of "jumping" once.
                let newSize = rect.size
                if previousContentSize != .zero && previousContentSize != newSize {
                    rescaleAnnotations(from: previousContentSize, to: newSize)
                }

                previousContentSize = newSize
                contentFrame = rect
            }
        }
    }
    
    // MARK: - Drawing Gesture (uses explicit drawing area size now)
    private func drawingGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("overlay"))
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

                // Normalize coordinates relative to the image size
                let startNormalized = normalize(startLocation, in: size)
                let endNormalized = normalize(endLocation, in: size)

                createAnnotation(
                    tool: selectedTool,
                    start: startNormalized,
                    end: endNormalized,
                    distance: distance
                )
            }
    }
    
    // MARK: - Annotation Creation
    private func createAnnotation(tool: ReportMarkupTool, start: CGPoint, end: CGPoint, distance: CGFloat) {
        var annotation = ReportAnnotation(
            tool: tool,
            startPoint: start,
            color: selectedColor.opacity(selectedOpacity),
            strokeWidth: strokeWidth
        )
        
        switch tool {
        case .pin:
            if distance < 10 {
                annotation.endPoint = nil
            } else {
                return // Don't create pin if dragged too far
            }
            
        case .line, .doubleLine, .arrow:
            guard distance > 10 else { return } // avoid tiny shapes
            annotation.endPoint = end
            
        case .square, .circle:
            guard distance > 10 else { return }
            annotation.endPoint = end
            
        case .freehand:
            annotation.endPoint = end
            
        case .text:
            annotation.endPoint = nil
            annotation.text = "Text"
            
        case .measure:
            annotation.endPoint = end
            let actualDistance = hypot(
                (end.x - start.x) * 1000,
                (end.y - start.y) * 1000
            )
            annotation.text = String(format: "%.1f units", actualDistance)
        }
        
        onAnnotationCreated(annotation)
    }
    
    // MARK: - Annotation View
    @ViewBuilder
    private func annotationView(_ annotation: ReportAnnotation, in size: CGSize) -> some View {
        let startPoint = denormalize(annotation.startPoint, in: size)
        let isSelected = selectedAnnotation?.id == annotation.id
        
        switch annotation.tool {
        case .pin:
            pinView(at: startPoint, annotation: annotation, isSelected: isSelected, size: size)
            
        case .line:
            if let endPoint = annotation.endPoint {
                lineView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .doubleLine:
            if let endPoint = annotation.endPoint {
                doubleLineView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .square:
            if let endPoint = annotation.endPoint {
                rectangleView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .circle:
            if let endPoint = annotation.endPoint {
                circleView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .arrow:
            if let endPoint = annotation.endPoint {
                arrowView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .freehand:
            if let endPoint = annotation.endPoint {
                freehandView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
            
        case .text:
            textView(at: startPoint, annotation: annotation, isSelected: isSelected, size: size)
            
        case .measure:
            if let endPoint = annotation.endPoint {
                measureView(from: startPoint, to: denormalize(endPoint, in: size), annotation: annotation, isSelected: isSelected, size: size)
            }
        }
    }
    
    // MARK: - Specific Annotation Views
    @ViewBuilder
    private func pinView(at point: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        ZStack {
            Circle()
                .fill(annotation.color)
                .frame(width: 12, height: 12)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                )
            
            if isSelected {
                Circle()
                    .stroke(Color.accentColor, lineWidth: 3)
                    .frame(width: 18, height: 18)
            }
        }
        .position(point)
        .overlay(
            draggableHandle(
                position: point,
                annotationId: annotation.id,
                isStart: true,
                isVisible: isSelected,
                size: size
            )
        )
    }
    
    @ViewBuilder
    private func lineView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let visualPath = Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        visualPath
            .stroke(annotation.color, lineWidth: annotation.strokeWidth)
        // Invisible fat path to expand hit area (now hit-testable)
        visualPath
            .stroke(Color.clear.opacity(0.01), lineWidth: 20)
        .overlay(
            Group {
                if isSelected {
                    draggableHandle(position: start, annotationId: annotation.id, isStart: true, isVisible: true, size: size)
                    draggableHandle(position: end, annotationId: annotation.id, isStart: false, isVisible: true, size: size)
                }
            }
        )
    }
    
    @ViewBuilder
    private func doubleLineView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let offset = calculatePerpendicularOffset(from: start, to: end, distance: 4)
        
        ForEach([-1, 1], id: \.self) { multiplier in
            let visualPath = Path { path in
                path.move(to: CGPoint(
                    x: start.x + offset.dx * CGFloat(multiplier),
                    y: start.y + offset.dy * CGFloat(multiplier)
                ))
                path.addLine(to: CGPoint(
                    x: end.x + offset.dx * CGFloat(multiplier),
                    y: end.y + offset.dy * CGFloat(multiplier)
                ))
            }
            visualPath.stroke(annotation.color, lineWidth: annotation.strokeWidth)
            visualPath.stroke(Color.clear.opacity(0.01), lineWidth: 20) // expanded hit area
        }
        .overlay(
            Group {
                if isSelected {
                    draggableHandle(position: start, annotationId: annotation.id, isStart: true, isVisible: true, size: size)
                    draggableHandle(position: end, annotationId: annotation.id, isStart: false, isVisible: true, size: size)
                }
            }
        )
    }
    
    @ViewBuilder
    private func rectangleView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        // Ensure rect is always top-left origin for calculations
        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
        
        if let fill = annotation.fillColor {
            Path { $0.addRect(rect) }
                .fill(fill.opacity(0.35))
        }
        Path { $0.addRect(rect) }
            .stroke(annotation.color, lineWidth: annotation.strokeWidth)

        // Invisible stroke limited to the rectangle bounds to enlarge the hit-area
        Path { $0.addRect(rect) }
            .stroke(Color.clear.opacity(0.01), lineWidth: 20)
        .overlay(
            Group {
                if isSelected {
                    if isShapeEditMode {
                        // Four corner handles while editing
                        cornerHandle(position: rect.origin, annotationId: annotation.id, corner: .topLeft, size: size)
                        cornerHandle(position: CGPoint(x: rect.maxX, y: rect.minY), annotationId: annotation.id, corner: .topRight, size: size)
                        cornerHandle(position: CGPoint(x: rect.minX, y: rect.maxY), annotationId: annotation.id, corner: .bottomLeft, size: size)
                        cornerHandle(position: CGPoint(x: rect.maxX, y: rect.maxY), annotationId: annotation.id, corner: .bottomRight, size: size)
                    }
                }
            }
        )
    }
    
    @ViewBuilder
    private func circleView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        // Treat circle as general ellipse bounded by start/end rectangle – enables oval editing
        let minDim: CGFloat = 2
        let width = max(abs(end.x - start.x), minDim)
        let height = max(abs(end.y - start.y), minDim)
        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: width,
            height: height
        )

        if let fill = annotation.fillColor {
            Path { $0.addEllipse(in: rect) }
                .fill(fill.opacity(0.35))
        }
        Path { $0.addEllipse(in: rect) }
            .stroke(annotation.color, lineWidth: annotation.strokeWidth)

        // Invisible stroke limited to the ellipse bounds to enlarge the hit-area
        Path { $0.addEllipse(in: rect) }
            .stroke(Color.clear.opacity(0.01), lineWidth: 20)
        .overlay(
            Group {
                if isSelected {
                    if isShapeEditMode {
                        cornerHandle(position: rect.origin, annotationId: annotation.id, corner: .topLeft, size: size)
                        cornerHandle(position: CGPoint(x: rect.maxX, y: rect.minY), annotationId: annotation.id, corner: .topRight, size: size)
                        cornerHandle(position: CGPoint(x: rect.minX, y: rect.maxY), annotationId: annotation.id, corner: .bottomLeft, size: size)
                        cornerHandle(position: CGPoint(x: rect.maxX, y: rect.maxY), annotationId: annotation.id, corner: .bottomRight, size: size)
                    }
                }
            }
        )
    }
    
    @ViewBuilder
    private func arrowView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let visualPath = Path { path in
            path.move(to: start)
            path.addLine(to: end)
            
            // Add arrowhead
            let arrowLength: CGFloat = 15
            let arrowAngle: CGFloat = 0.5
            let lineAngle = atan2(end.y - start.y, end.x - start.x)
            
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
        visualPath.stroke(annotation.color, lineWidth: annotation.strokeWidth)
        visualPath.stroke(Color.clear.opacity(0.01), lineWidth: 20) // expanded hit area
        .overlay(
            Group {
                if isSelected {
                    draggableHandle(position: start, annotationId: annotation.id, isStart: true, isVisible: true, size: size)
                    draggableHandle(position: end, annotationId: annotation.id, isStart: false, isVisible: true, size: size)
                }
            }
        )
    }
    
    @ViewBuilder
    private func freehandView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let visualPath = Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        visualPath.stroke(annotation.color, lineWidth: annotation.strokeWidth)
        visualPath.stroke(Color.clear.opacity(0.01), lineWidth: 20) // expanded hit area
        .overlay(
            Group {
                if isSelected {
                    draggableHandle(position: start, annotationId: annotation.id, isStart: true, isVisible: true, size: size)
                    draggableHandle(position: end, annotationId: annotation.id, isStart: false, isVisible: true, size: size)
                }
            }
        )
    }
    
    @ViewBuilder
    private func textView(at point: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        Text(annotation.text)
            .font(.system(size: 16, weight: .medium))
            .foregroundColor(annotation.color)
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                    )
            )
            .position(point)
            .overlay(
                draggableHandle(
                    position: point,
                    annotationId: annotation.id,
                    isStart: true,
                    isVisible: isSelected,
                    size: size
                )
            )
    }
    
    @ViewBuilder
    private func measureView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let visualPath = Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        visualPath.stroke(annotation.color, lineWidth: annotation.strokeWidth)
        visualPath.stroke(Color.clear.opacity(0.01), lineWidth: 20) // expanded hit area
        .overlay(
            Text(annotation.text)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(annotation.color)
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.8))
                )
                .position(CGPoint(
                    x: (start.x + end.x) / 2,
                    y: (start.y + end.y) / 2
                ))
        )
        .overlay(
            Group {
                if isSelected {
                    draggableHandle(position: start, annotationId: annotation.id, isStart: true, isVisible: true, size: size)
                    draggableHandle(position: end, annotationId: annotation.id, isStart: false, isVisible: true, size: size)
                }
            }
        )
    }
    
    // MARK: - Draggable Handle
    @ViewBuilder
    private func draggableHandle(position: CGPoint, annotationId: UUID, isStart: Bool, isVisible: Bool, size: CGSize) -> some View {
        if isVisible {
            Circle()
                .fill(Color.white)
                .overlay(Circle().stroke(Color.accentColor, lineWidth: 2))
                .frame(width: 20, height: 20)
                .position(position)
                .highPriorityGesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named("overlay"))
                        .onChanged { value in
                            updateAnnotationPosition(
                                id: annotationId,
                                newPosition: normalize(value.location, in: size),
                                isStart: isStart
                            )
                        }
                )
        }
    }

    // MARK: – Corner editing helpers

    private enum RectCorner {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    @ViewBuilder
    private func cornerHandle(position: CGPoint, annotationId: UUID, corner: RectCorner, size: CGSize) -> some View {
        Circle()
            .fill(Color.white)
            .overlay(Circle().stroke(Color.accentColor, lineWidth: 2))
            .frame(width: 18, height: 18)
            .position(position)
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("overlay"))
                    .onChanged { value in
                        updateRectangleCorner(id: annotationId, corner: corner, newPosition: normalize(value.location, in: size))
                    }
            )
    }

    private func updateRectangleCorner(id: UUID, corner: RectCorner, newPosition: CGPoint) {
        guard let idx = annotations.firstIndex(where: { $0.id == id }), var end = annotations[idx].endPoint else { return }

        var start = annotations[idx].startPoint

        switch corner {
        case .topLeft:
            start = newPosition
        case .topRight:
            start.y = newPosition.y
            end.x = newPosition.x
        case .bottomLeft:
            start.x = newPosition.x
            end.y = newPosition.y
        case .bottomRight:
            end = newPosition
        }

        // Re-normalise so that start is always top-left and end bottom-right
        let xMin = min(start.x, end.x)
        let xMax = max(start.x, end.x)
        let yMin = min(start.y, end.y)
        let yMax = max(start.y, end.y)

        var updated = annotations[idx]
        updated.startPoint = CGPoint(x: xMin, y: yMin)
        updated.endPoint = CGPoint(x: xMax, y: yMax)

        annotations[idx] = updated
        selectedAnnotation = updated // keep binding in sync so toolbar reflects live size
        onAnnotationUpdated(updated)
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
        guard size.width > 0 && size.height > 0 else { return .zero }
        return CGPoint(x: max(0, min(1, point.x / size.width)), y: max(0, min(1, point.y / size.height)))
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
    
    private func updateAnnotationPosition(id: UUID, newPosition: CGPoint, isStart: Bool) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        
        var updatedAnnotation = annotations[index]
        if isStart {
            updatedAnnotation.startPoint = newPosition
        } else {
            updatedAnnotation.endPoint = newPosition
        }
        
        annotations[index] = updatedAnnotation
        onAnnotationUpdated(updatedAnnotation)
    }

    // NEW: Moves the entire annotation by an offset produced from a drag gesture
    private func moveAnnotation(id: UUID, translation: CGSize, in size: CGSize) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }

        // Convert pixel translation into normalised (0-1) offset
        let dx = translation.width / size.width
        let dy = translation.height / size.height

        var updated = annotations[index]
        updated.startPoint.x = max(0, min(1, updated.startPoint.x + dx))
        updated.startPoint.y = max(0, min(1, updated.startPoint.y + dy))

        if var end = updated.endPoint {
            end.x = max(0, min(1, end.x + dx))
            end.y = max(0, min(1, end.y + dy))
            updated.endPoint = end
        }

        if !updated.points.isEmpty {
            updated.points = updated.points.map { pt in
                CGPoint(x: max(0, min(1, pt.x + dx)), y: max(0, min(1, pt.y + dy)))
            }
        }

        annotations[index] = updated
        onAnnotationUpdated(updated)
    }

    // Rescales every annotation's normalised coordinates when the underlying blueprint size changes.
    private func rescaleAnnotations(from old: CGSize, to new: CGSize) {
        guard old.width > 0, old.height > 0, new.width > 0, new.height > 0 else { return }

        let scaleX = old.width / new.width
        let scaleY = old.height / new.height

        for index in annotations.indices {
            var updated = annotations[index]
            updated.startPoint.x *= scaleX
            updated.startPoint.y *= scaleY

            if var end = updated.endPoint {
                end.x *= scaleX
                end.y *= scaleY
                updated.endPoint = end
            }

            if !updated.points.isEmpty {
                updated.points = updated.points.map { CGPoint(x: $0.x * scaleX, y: $0.y * scaleY) }
            }

            annotations[index] = updated
            onAnnotationUpdated(updated)
        }
    }
}

// MARK: - Preview
#Preview {
    ReportAnnotationOverlay(
        annotations: .constant([]),
        selectedTool: .constant(.pin),
        selectedColor: .constant(.blue),
        selectedOpacity: .constant(1.0),
        strokeWidth: .constant(2.0),
        isDrawingEnabled: .constant(true),
        selectedAnnotation: .constant(nil),
        isShapeEditMode: .constant(false),
        onAnnotationTapped: { _ in },
        onAnnotationLongPressed: { _ in },
        onAnnotationUpdated: { _ in },
        onAnnotationCreated: { _ in }
    )
} 
