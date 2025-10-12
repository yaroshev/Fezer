/// CanvasOverlayView.swift
/// ----------------------
/// Transparent overlay that hosts all CAShapeLayers representing markup.
/// Aligns itself with the visible document frame (image, PDF, etc.) by observing
/// `NotificationNames.blueprintViewportChanged` posted by `FileViewerViewController`.
///
/// Integration points:
/// 1. Instantiated by `ReportsModeView` when Mark-Up mode activates and inserted
///    above `ViewfinderContainer`.
/// 2. Receives drawing commands from `ShapeDrawingManager` and editing commands
///    from `ShapeEditor`.
/// 3. Publishes shape selection events back to `ReportsModeViewModel` via Combine.

import UIKit
import Combine
import PencilKit
import PDFKit

public final class CanvasOverlayView: UIView, PKCanvasViewDelegate {
    private weak var viewModel: ReportsModeViewModel?
    private var projectId: UUID
    private var drawingManager: ShapeDrawingManager!
    private var cancellable: AnyCancellable?
    private var shapeSub: AnyCancellable?
    private var pinSub: AnyCancellable?
    private var pinRemovedSub: AnyCancellable?
    // Pan recogniser responsible for moving selected shape
    private var movePanRecognizer: UIPanGestureRecognizer!
    // Navigation bridge recognisers
    private var pinchBridgeRecognizer: UIPinchGestureRecognizer!
    private var twoFingerPanBridgeRecognizer: UIPanGestureRecognizer!

    // Map shape id to its ShapeView wrapper
    private var shapeViews: [UUID: ShapeView] = [:]
    private var pinViews: [UUID: AnnotationPinView] = [:]
    private var selectedShapeId: UUID? {
        didSet {
            updateSelectionVisuals()
            NotificationCenter.default.post(name: NotificationNames.shapeSelectionChanged, object: selectedShapeId)
            handleEditorAttachment()
        }
    }

    private var shapeEditor: ShapeEditor!
    
    // MARK: - Attachment to document view
    /// Ensures the overlay lives inside the underlying document view (UIImageView / PDFView) so that
    /// it inherits all zoom & pan transforms automatically. Call after the view is inserted in the
    /// hierarchy or whenever the hierarchy might change.
    /// Attempts to locate the underlying `UIImageView` (inside a `UIScrollView`) or `PDFView`
    /// that displays the current document and re-parents the overlay into it so it inherits all
    /// zoom/pan transforms automatically.
    private func attachToDocumentView() {
        guard let docView = findDocumentView(in: self.window) else { return }
        // Skip if already inside
        if self.superview === docView { return }
        // Enable interaction for UIImageView (disabled by default) so overlay can receive touches.
        if let img = docView as? UIImageView, img.isUserInteractionEnabled == false {
            img.isUserInteractionEnabled = true
        }
        self.removeFromSuperview()
        docView.addSubview(self)
        self.frame = docView.bounds
        self.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    // Recursively search the view tree for the first matching document view.
    private func findDocumentView(in root: UIView?) -> UIView? {
        guard let root = root else { return nil }
        if root is PDFView { return root }
        if let imgView = root as? UIImageView, imgView.image != nil { return imgView }
        for sub in root.subviews {
            if let found = findDocumentView(in: sub) { return found }
        }
        return nil
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        // Re-attach once the view is in the window hierarchy – at this point underlying document
        // views are guaranteed to exist.
        attachToDocumentView()
    }

    // For move gesture
    private var moveStartPoint: CGPoint = .zero
    private var originalLayerPosition: CGPoint = .zero

    // Freehand drawing canvas (PencilKit) – lazily created when needed
    private var pkCanvas: PKCanvasView?
    private var pkToolPicker: PKToolPicker? = {
        if #available(iOS 14.0, *) {
            return PKToolPicker()
        } else {
            return nil
        }
    }()

    private var modeSub: AnyCancellable?
    // Track how many strokes already persisted for the current PK session
    private var committedStrokeCount: Int = 0

    // MARK: - Init
    public init(viewModel: ReportsModeViewModel, projectId: UUID) {
        self.viewModel = viewModel
        self.projectId = projectId
        super.init(frame: .zero)
        commonInit()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    func updateWith(viewModel: ReportsModeViewModel) {
        self.viewModel = viewModel
        drawingManager.updateViewModel(viewModel)
        // Re-subscribe to mode updates for new view model
        modeSub?.cancel()
        observeInteractionMode()
    }

    private func commonInit() {
        backgroundColor = .clear
        drawingManager = ShapeDrawingManager(canvas: self, viewModel: viewModel)
        shapeEditor = ShapeEditor(canvas: self)
        renderExistingShapes()
        renderExistingPins()
        shapeSub = DraftManager.shared.shapeAdded.sink { [weak self] shape in
            self?.render(shape: shape)
        }
        pinSub = DraftManager.shared.pinAdded.sink { [weak self] pin in
            self?.render(pin: pin)
        }
        pinRemovedSub = DraftManager.shared.pinRemoved.sink { [weak self] id in
            guard let self = self, let pv = self.pinViews[id] else { return }
            pv.removeFromSuperview()
            self.pinViews.removeValue(forKey: id)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(handleStyleUpdated(_:)), name: NotificationNames.shapeStyleUpdated, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDraftReload), name: NotificationNames.draftReloaded, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleShapeRemoved(_:)), name: NotificationNames.shapeRemoved, object: nil)
        attachMovePan()
        attachNavigationBridges()
        observeInteractionMode()
        
        // Ensure overlay attaches to underlying document view once hierarchy is ready.
        DispatchQueue.main.async { [weak self] in
            self?.attachToDocumentView()
        }
    }

    private func handleEditorAttachment() {
        shapeEditor.detach()
        guard let sid = selectedShapeId, let sv = shapeViews[sid] else { return }
        shapeEditor.attach(to: sv, shapeId: sid)
    }

    private func renderExistingShapes() {
        guard let draft = DraftManager.shared.currentDraft else { return }
        for shape in draft.shapes { render(shape: shape) }
    }

    private func renderExistingPins() {
        guard let draft = DraftManager.shared.currentDraft else { return }
        for pin in draft.annotationPins { render(pin: pin) }
    }

    private func render(shape: ShapeModel) {
        guard shape.points.count >= 2 else { return }
        let toolType = ReportsModeViewModel.ShapeToolType(rawValue: shape.kind) ?? .line
        var path: UIBezierPath
        if toolType == .square && shape.points.count >= 4 {
            path = UIBezierPath()
            path.move(to: shape.points[0])
            for idx in 1..<4 { path.addLine(to: shape.points[idx]) }
            path.close()
        } else {
            let p1 = shape.points[0]
            let p2 = shape.points[1]
            path = drawingManager.path(for: toolType, from: p1, to: p2)
        }
        // Create ShapeView wrapper
        let sv = ShapeView(shape: shape, path: path, projectId: projectId)
        // Position ShapeView at correct location in canvas coordinate space
        sv.frame = path.bounds
        sv.frame.origin = path.bounds.origin // already set, but ensure
        addSubview(sv)
        shapeViews[shape.id] = sv
    }

    private func render(pin: AnnotationPin) {
        let pv = AnnotationPinView(pin: pin)
        pv.center = CGPoint(x: pin.x, y: pin.y)
        // Set callbacks
        pv.onMoved = { [weak self] newCenter in
            guard let self = self else { return }
            DraftManager.shared.update(pinId: pin.id, x: Double(newCenter.x), y: Double(newCenter.y))
        }
        pv.onTapped = { [weak self] in
            guard let self = self else { return }
            // Create or fetch annotation linked to this pin
            let annotation = AnnotationModel(shapeId: pin.id, pageId: pin.pageId, text: "")
            DraftManager.shared.add(annotation: annotation)
            NotificationCenter.default.post(name: NotificationNames.openAnnotation, object: nil, userInfo: ["annotation": annotation])
        }
        addSubview(pv)
        pinViews[pin.id] = pv
    }

    // MARK: - Selection via touches
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        guard touches.count == 1, let touch = touches.first else { return }
        let pt = touch.location(in: self)

        // If Pin tool is active → create pin
        if let vm = viewModel {
            if case .drawing(let tool) = vm.mode, tool == .pin {
                let pageId = FileSelectionManager.shared.getLastOpenedFileId(for: projectId)
                let pin = AnnotationPin(pageId: pageId, x: Double(pt.x), y: Double(pt.y))
                DraftManager.shared.add(pin: pin)
                // Pin created
                return
            }
        }

        // Ignore touches on resize handles
        if let hit = hitTest(pt, with: event), hit is ResizeHandleView { return }

        for view in subviews.reversed() {
            guard let sv = view as? ShapeView else { continue }
            let local = sv.convert(pt, from: self)
            if let cgPath = sv.pathLayer.path, UIBezierPath(cgPath: cgPath).contains(local) {
                // Enter edit mode – deselect any active drawing tool so new shapes aren’t created while moving existing ones
                if let vm = viewModel {
                    vm.selectedShapeTool = nil
                    vm.mode = .editing
                }
                selectedShapeId = sv.shapeId
                return
            }
        }
        selectedShapeId = nil
    }

    private func updateSelectionVisuals() {
        for (id, sv) in shapeViews {
            let isSelected = (id == selectedShapeId)

            // Visual highlight
            if isSelected {
                sv.layer.shadowColor = UIColor.systemBlue.cgColor
                sv.layer.shadowRadius = 4
                sv.layer.shadowOpacity = 0.8
            } else {
                sv.layer.shadowOpacity = 0
            }


        }
    }

    @objc private func handleStyleUpdated(_ note: Foundation.Notification) {
        guard let shapeId = note.userInfo?["id"] as? UUID,
              let style = note.userInfo?["style"] as? ShapeStyle,
              let sv = shapeViews[shapeId] else { return }
        sv.applyStyle(style)
    }

    @objc private func handleDraftReload() {
        // Remove all existing shape & pin views
        for sv in shapeViews.values { sv.removeFromSuperview() }
        shapeViews.removeAll()
        for pv in pinViews.values { pv.removeFromSuperview() }
        pinViews.removeAll()
        // Clear selection and re-render
        selectedShapeId = nil
        renderExistingShapes()
        renderExistingPins()
    }

    @objc private func handleShapeRemoved(_ note: Foundation.Notification) {
        if let id = note.userInfo?["id"] as? UUID, let sv = shapeViews[id] {
            sv.removeFromSuperview()
            shapeViews.removeValue(forKey: id)
            selectedShapeId = nil
        }
    }

    // MARK: - Move
    private func attachMovePan() {
        movePanRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handleMovePan(_:)))
        movePanRecognizer.maximumNumberOfTouches = 1 // ensure multi-touch gestures remain free for navigation
        addGestureRecognizer(movePanRecognizer)
        movePanRecognizer.delegate = self
    }

    // MARK: - Navigation (pinch / two-finger pan) bridging
    private func attachNavigationBridges() {
        // Pinch → zoom underlying scroll/PDF view
        pinchBridgeRecognizer = UIPinchGestureRecognizer(target: self, action: #selector(handlePinchBridge(_:)))
        pinchBridgeRecognizer.delegate = self
        addGestureRecognizer(pinchBridgeRecognizer)

        // Two-finger pan → scroll underlying scroll view
        twoFingerPanBridgeRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handleTwoFingerPanBridge(_:)))
        twoFingerPanBridgeRecognizer.minimumNumberOfTouches = 2
        twoFingerPanBridgeRecognizer.maximumNumberOfTouches = 2
        twoFingerPanBridgeRecognizer.delegate = self
        addGestureRecognizer(twoFingerPanBridgeRecognizer)
    }

    // Locate nearest UIScrollView or PDFView inside the view hierarchy (excluding self)
    private func nearestScrollView() -> UIScrollView? {
        func search(_ view: UIView) -> UIScrollView? {
            if let s = view as? UIScrollView { return s }
            for sub in view.subviews {
                if let found = search(sub) { return found }
            }
            return nil
        }
        var v: UIView? = self.superview
        while let current = v {
            if let found = search(current) { return found }
            v = current.superview
        }
        return nil
    }

    private func nearestPDFView() -> PDFView? {
        func search(_ view: UIView) -> PDFView? {
            if let p = view as? PDFView { return p }
            for sub in view.subviews {
                if let found = search(sub) { return found }
            }
            return nil
        }
        var v: UIView? = self.superview
        while let current = v {
            if let found = search(current) { return found }
            v = current.superview
        }
        return nil
    }

    @objc private func handlePinchBridge(_ gr: UIPinchGestureRecognizer) {
        // Forward zoom factor to underlying viewer
        if let scroll = nearestScrollView() {
            let proposedScale = scroll.zoomScale * gr.scale
            let clamped = min(max(proposedScale, scroll.minimumZoomScale), scroll.maximumZoomScale)
            scroll.setZoomScale(clamped, animated: false)
            gr.scale = 1.0
            if gr.state == .ended || gr.state == .cancelled { notifyViewportUpdate(from: scroll) }
        } else if let pdf = nearestPDFView() {
            pdf.scaleFactor = max(pdf.minScaleFactor, min(pdf.maxScaleFactor, pdf.scaleFactor * gr.scale))
            gr.scale = 1.0
            // No explicit viewport update needed – PDFView will post internally via KVO, but we mirror for consistency
            notifyViewportUpdate(from: pdf)
        }
    }

    @objc private func handleTwoFingerPanBridge(_ gr: UIPanGestureRecognizer) {
        guard let scroll = nearestScrollView() else { return }
        let translation = gr.translation(in: scroll)
        var newOffset = CGPoint(x: scroll.contentOffset.x - translation.x, y: scroll.contentOffset.y - translation.y)
        // Clamp within content bounds
        newOffset.x = max(0, min(newOffset.x, scroll.contentSize.width  - scroll.bounds.width))
        newOffset.y = max(0, min(newOffset.y, scroll.contentSize.height - scroll.bounds.height))
        scroll.setContentOffset(newOffset, animated: false)
        gr.setTranslation(.zero, in: scroll)
        if gr.state == .ended || gr.state == .cancelled { notifyViewportUpdate(from: scroll) }
    }

    private func notifyViewportUpdate(from view: UIView) {
        let frame = view.convert(view.bounds, to: nil)
        NotificationCenter.default.post(name: NotificationNames.blueprintViewportChanged, object: nil, userInfo: ["contentFrame": frame])
    }

    @objc private func handleMovePan(_ gr: UIPanGestureRecognizer) {
        guard let shapeId = selectedShapeId, let sv = shapeViews[shapeId] else { return }
        let translation = gr.translation(in: self)
        switch gr.state {
        case .began:
            UndoRedoManager.shared.pushCurrentState()
            originalLayerPosition = sv.center
        case .changed:
            let newCenter = CGPoint(x: originalLayerPosition.x + translation.x, y: originalLayerPosition.y + translation.y)
            sv.center = newCenter
        case .ended, .cancelled:
            if var draft = DraftManager.shared.currentDraft, let idx = draft.shapes.firstIndex(where: { $0.id == shapeId }) {
                let dx = translation.x
                let dy = translation.y
                var pts = draft.shapes[idx].points
                pts = pts.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
                draft.shapes[idx].points = pts
                DraftManager.shared.currentDraft = draft
                try? LocalDraftStore.shared.save(draft)
            }
        default: break
        }
    }

    private func observeInteractionMode() {
        modeSub = viewModel?.$mode.sink { [weak self] newMode in
            guard let self = self else { return }
            // Propagate interaction lock to disable underlying scroll when needed
            let active: Bool
            switch newMode {
            case .drawing(_), .editing, .freehand:
                active = true
            default:
                active = false
            }
            NotificationCenter.default.post(name: NotificationNames.markupInteractionActive, object: nil, userInfo: ["active": active])
            
            switch newMode {
            case .freehand:
                self.showFreehandCanvas()
            default:
                self.hideFreehandCanvas()
            }
        }
    }

    private func showFreehandCanvas() {
        guard pkCanvas == nil else { return }
        let canvas = PKCanvasView(frame: bounds)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.delegate = self
        addSubview(canvas)
        committedStrokeCount = 0
        pkCanvas = canvas
        if let picker = pkToolPicker {
            picker.setVisible(true, forFirstResponder: canvas)
            picker.addObserver(canvas)
            canvas.becomeFirstResponder()
        }
    }

    private func hideFreehandCanvas() {
        guard let canvas = pkCanvas else { return }
        // Persist strokes before removal
        commitFreehandStrokes(from: canvas)

        if let picker = pkToolPicker {
            picker.setVisible(false, forFirstResponder: canvas)
            picker.removeObserver(canvas)
        }
        canvas.removeFromSuperview()
        pkCanvas = nil
    }

    // MARK: – Freehand persistence
    private func commitFreehandStrokes(from canvas: PKCanvasView) {
        let strokes = canvas.drawing.strokes
        guard committedStrokeCount < strokes.count else { return }
        let newStrokes = strokes[committedStrokeCount...]
        committedStrokeCount = strokes.count
        for stroke in newStrokes {
            var pts: [CGPoint] = []
            // Sample the stroke path at regular intervals (every 5%)
            let step: CGFloat = 0.05
            var t: CGFloat = 0.0
            while t <= 1.0 {
                pts.append(stroke.path.interpolatedLocation(at: t))
                t += step
            }
            // Fallback: ensure at least start and end points exist
            if pts.count < 2 {
                pts = [stroke.path.interpolatedLocation(at: 0), stroke.path.interpolatedLocation(at: 1)]
            }
            let shape = ShapeModel(kind: ReportsModeViewModel.ShapeToolType.freehand.rawValue, points: pts, style: ShapeStyle())
            DraftManager.shared.add(shape: shape)
        }
        // Clear drawing after commit to avoid duplicate persistence on next open
        canvas.drawing = PKDrawing()
    }

    // PKCanvasViewDelegate – flush strokes continuously to DraftManager
    public func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        commitFreehandStrokes(from: canvasView)
    }


}

extension CanvasOverlayView: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Prevent simultaneous pans when a resize handle is involved to eliminate jitter
        if (gestureRecognizer.view is ResizeHandleView) || (otherGestureRecognizer.view is ResizeHandleView) {
            return false
        }
        return true
    }

    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Block move-pan recogniser if the touch begins on a resize handle
        if gestureRecognizer === movePanRecognizer {
            if let target = touch.view, target is ResizeHandleView {
                return false
            }
        }
        return true
    }
} 
