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

public final class CanvasOverlayView: UIView {
    private weak var viewModel: ReportsModeViewModel?
    private var projectId: UUID?
    private var drawingManager: ShapeDrawingManager!
    private var cancellable: AnyCancellable?
    private var shapeSub: AnyCancellable?

    // Map shape id to its ShapeView wrapper
    private var shapeViews: [UUID: ShapeView] = [:]
    private var selectedShapeId: UUID? {
        didSet {
            updateSelectionVisuals()
            NotificationCenter.default.post(name: NotificationNames.shapeSelectionChanged, object: selectedShapeId)
            handleEditorAttachment()
        }
    }

    private var shapeEditor: ShapeEditor!

    // For move gesture
    private var moveStartPoint: CGPoint = .zero
    private var originalLayerPosition: CGPoint = .zero

    // Track viewport for stickiness
    private var contentFrame: CGRect = .zero {
        didSet { self.frame = contentFrame }
    }

    // Freehand drawing canvas (PencilKit) – lazily created when needed
    private var pkCanvas: PKCanvasView?
    private var pkToolPicker: PKToolPicker? = {
        if #available(iOS 14.0, *) {
            return PKToolPicker()
        } else {
            return nil
        }
    }()

    private var toolSub: AnyCancellable?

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
    }

    private func commonInit() {
        backgroundColor = .clear
        drawingManager = ShapeDrawingManager(canvas: self, viewModel: viewModel)
        shapeEditor = ShapeEditor(canvas: self)
        renderExistingShapes()
        shapeSub = DraftManager.shared.shapeAdded.sink { [weak self] shape in
            self?.render(shape: shape)
        }
        // Observe viewport changes
        NotificationCenter.default.addObserver(self, selector: #selector(handleViewport(_:)), name: NotificationNames.blueprintViewportChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleStyleUpdated(_:)), name: NotificationNames.shapeStyleUpdated, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDraftReload), name: NotificationNames.draftReloaded, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleShapeRemoved(_:)), name: NotificationNames.shapeRemoved, object: nil)
        attachTap()
        attachMovePan()
        observeSelectedTool()
    }

    private func handleEditorAttachment() {
        shapeEditor.detach()
        guard let sid = selectedShapeId, let sv = shapeViews[sid] else { return }
        shapeEditor.attach(to: sv, shapeId: sid)
    }

    @objc private func handleViewport(_ note: Foundation.Notification) {
        if let frame = note.userInfo?["contentFrame"] as? CGRect {
            contentFrame = frame
        }
    }

    private func renderExistingShapes() {
        guard let draft = DraftManager.shared.currentDraft else { return }
        for shape in draft.shapes { render(shape: shape) }
    }

    private func render(shape: ShapeModel) {
        guard shape.points.count >= 2 else { return }
        let p1 = shape.points[0]
        let p2 = shape.points[1]
        let path = drawingManager.path(for: ReportsModeViewModel.ShapeToolType(rawValue: shape.kind) ?? .line, from: p1, to: p2)
        // Create ShapeView wrapper
        let sv = ShapeView(shape: shape, path: path)
        // Position ShapeView at correct location in canvas coordinate space
        sv.frame = path.bounds
        sv.frame.origin = path.bounds.origin // already set, but ensure
        addSubview(sv)
        shapeViews[shape.id] = sv
    }

    // MARK: - Selection
    private func attachTap() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)
    }

    @objc private func handleTap(_ gr: UITapGestureRecognizer) {
        let pt = gr.location(in: self)
        // Iterate layers in reverse order (top-most first)
        for view in subviews.reversed() {
            guard let sv = view as? ShapeView else { continue }
            let local = sv.convert(pt, from: self)
            if let cgPath = sv.pathLayer.path, UIBezierPath(cgPath: cgPath).contains(local) {
                // Enter edit mode – deselect any active drawing tool so new shapes aren’t created while moving existing ones
                viewModel?.selectedShapeTool = nil
                NotificationCenter.default.post(name: NotificationNames.markupInteractionActive, object: nil, userInfo: ["active": false])
                selectedShapeId = sv.shapeId
                return
            }
        }
        // Tap on empty space clears selection
        selectedShapeId = nil
    }

    private func updateSelectionVisuals() {
        for (id, sv) in shapeViews {
            if id == selectedShapeId {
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
        // Remove all existing shape views
        for sv in shapeViews.values { sv.removeFromSuperview() }
        shapeViews.removeAll()
        // Clear selection and re-render
        selectedShapeId = nil
        renderExistingShapes()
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
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleMovePan(_:)))
        addGestureRecognizer(pan)
        pan.delegate = self
    }

    @objc private func handleMovePan(_ gr: UIPanGestureRecognizer) {
        guard let shapeId = selectedShapeId, let sv = shapeViews[shapeId] else { return }
        let translation = gr.translation(in: self)
        switch gr.state {
        case .began:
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

    private func observeSelectedTool() {
        toolSub = viewModel?.$selectedShapeTool.sink { [weak self] tool in
            guard let self = self else { return }
            if tool == .freehand {
                self.showFreehandCanvas()
            } else {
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
        addSubview(canvas)
        pkCanvas = canvas
        if let picker = pkToolPicker {
            picker.setVisible(true, forFirstResponder: canvas)
            picker.addObserver(canvas)
            canvas.becomeFirstResponder()
        }
    }

    private func hideFreehandCanvas() {
        guard let canvas = pkCanvas else { return }
        if let picker = pkToolPicker {
            picker.setVisible(false, forFirstResponder: canvas)
            picker.removeObserver(canvas)
        }
        canvas.removeFromSuperview()
        pkCanvas = nil
    }
}

extension CanvasOverlayView: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
} 