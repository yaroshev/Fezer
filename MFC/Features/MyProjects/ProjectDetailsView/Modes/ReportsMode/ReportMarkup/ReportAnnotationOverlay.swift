import SwiftUI

/// Annotation overlay for report mode that handles annotation rendering and interaction
struct ReportAnnotationOverlay: View {
    @Binding var annotations: [ReportAnnotation]
    @Binding var selectedTool: ReportMarkupTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var isDrawingEnabled: Bool
    @Binding var selectedAnnotation: ReportAnnotation?
    
    let onAnnotationTapped: (ReportAnnotation) -> Void
    let onAnnotationUpdated: (ReportAnnotation) -> Void
    let onAnnotationCreated: (ReportAnnotation) -> Void
    
    // Gesture state
    @GestureState private var dragStart: CGPoint? = nil
    @GestureState private var dragCurrent: CGPoint? = nil
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Drawing capture layer
                if isDrawingEnabled {
                    Color.clear
                        .contentShape(Rectangle())
                        .highPriorityGesture(drawingGesture(in: geometry), including: .all)
                } else {
                    Color.clear
                }
                
                // Render existing annotations
                ForEach(annotations) { annotation in
                    annotationView(annotation, in: geometry.size)
                        .gesture(
                            DragGesture()
                                .onEnded { value in
                                    // Allow dragging the whole annotation when not currently drawing
                                    if !isDrawingEnabled {
                                        moveAnnotation(id: annotation.id, translation: value.translation, in: geometry.size)
                                    }
                                }
                        )
                        .onTapGesture {
                            selectedAnnotation = annotation
                            onAnnotationTapped(annotation)
                        }
                }
                
                // Preview while drawing
                if let start = dragStart, let current = dragCurrent {
                    annotationPreview(
                        tool: selectedTool,
                        start: start,
                        end: current,
                        color: selectedColor,
                        strokeWidth: strokeWidth
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
                let startNormalized = normalize(startLocation, in: geometry.size)
                let endNormalized = normalize(endLocation, in: geometry.size)
                
                // Create annotation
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
            color: selectedColor,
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
            annotation.endPoint = end
            
        case .square, .circle:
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
        Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
            .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
        
        Path { path in
            path.addRect(rect)
        }
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
    private func circleView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        let radius = hypot(end.x - start.x, end.y - start.y)
        
        Path { path in
            path.addEllipse(in: CGRect(
                x: start.x - radius,
                y: start.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
        }
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
    private func arrowView(from start: CGPoint, to end: CGPoint, annotation: ReportAnnotation, isSelected: Bool, size: CGSize) -> some View {
        Path { path in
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
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
        Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
        Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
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
                .gesture(
                    DragGesture()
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
}

// MARK: - Preview
#Preview {
    ReportAnnotationOverlay(
        annotations: .constant([]),
        selectedTool: .constant(.pin),
        selectedColor: .constant(.blue),
        strokeWidth: .constant(2.0),
        isDrawingEnabled: .constant(true),
        selectedAnnotation: .constant(nil),
        onAnnotationTapped: { _ in },
        onAnnotationUpdated: { _ in },
        onAnnotationCreated: { _ in }
    )
} 