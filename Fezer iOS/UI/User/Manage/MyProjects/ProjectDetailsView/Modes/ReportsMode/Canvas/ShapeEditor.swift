/// ShapeEditor.swift
/// -----------------
/// Provides editing interactions for existing shapes – selection, move, resize.
/// Handles attachment/detachment of resize handles (`UIView`s) to `ShapeView`.
///
/// Current implementation: supports corner resize for line/square/circle (first two points model).

import UIKit
import SwiftUI

final class ShapeEditor: NSObject {
    private weak var canvas: CanvasOverlayView?

    // Each handle ties to a point index in ShapeModel
    private struct HandleInfo { let view: UIView; let pointIndex: Int }
    private var handles: [HandleInfo] = []

    private var activeShapeId: UUID?
    private var activeShapeView: ShapeView?
    private var originalPoints: [CGPoint] = []

    init(canvas: CanvasOverlayView) { self.canvas = canvas }

    func attach(to shapeView: ShapeView, shapeId: UUID) {
        detach()
        activeShapeId = shapeId
        activeShapeView = shapeView
        guard let cv = canvas, var draft = DraftManager.shared.currentDraft,
              let shapeIndex = draft.shapes.firstIndex(where: { $0.id == shapeId }) else { return }
        // MIGRATION: if a square still has only 2 points (legacy), expand to 4 corner points so each can be edited independently (trapezoid support)
        var shape = draft.shapes[shapeIndex]
        if shape.kind == ReportsModeViewModel.ShapeToolType.square.rawValue && shape.points.count == 2 {
            let p1 = shape.points[0]
            let p2 = shape.points[1]
            let pA = p1
            let pB = CGPoint(x: p2.x, y: p1.y)
            let pC = p2
            let pD = CGPoint(x: p1.x, y: p2.y)
            shape.points = [pA,pB,pC,pD]
            UndoRedoManager.shared.pushCurrentState()
            draft.shapes[shapeIndex] = shape
            DraftManager.shared.currentDraft = draft
            try? LocalDraftStore.shared.save(draft)
        }

        originalPoints = shape.points
        // Create handle for each point (square/trapezoid) or special placement for circle
        if shape.kind == ReportsModeViewModel.ShapeToolType.circle.rawValue {
            addCircleHandles(for: shape, in: shapeView)
            return
        }

        // Default: one handle per stored point
        for (idx, pt) in shape.points.enumerated() {
            let h = makeHandle()
            // Place handle in shapeView's coordinate space
            let localPt = shapeView.convert(pt, from: cv)
            h.center = localPt
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            h.addGestureRecognizer(pan)
            shapeView.addSubview(h)
            handles.append(HandleInfo(view: h, pointIndex: idx))
        }
    }

    func detach() {
        handles.forEach { $0.view.removeFromSuperview() }
        handles.removeAll()
        activeShapeId = nil
        activeShapeView = nil
        originalPoints = []
    }

    private func makeHandle() -> UIView {
        // Provide generous hit area and reuse dedicated subclass for better gesture handling
        let size: CGFloat = 44
        let v = ResizeHandleView(frame: CGRect(x: 0, y: 0, width: size, height: size))
        return v
    }

    private func path(for type: ReportsModeViewModel.ShapeToolType, p1: CGPoint, p2: CGPoint) -> UIBezierPath {
        switch type {
        case .line: return baseLine(p1,p2)
        case .arrow: return arrowPath(p1,p2)
        case .equal: return equalPath(p1,p2)
        case .measure: return measurePath(p1,p2)
        case .square:
            // If we have migrated to 4 points, build polygon path; otherwise fallback to rect.
            if originalPoints.count >= 4 {
                let path = UIBezierPath()
                path.move(to: originalPoints[0])
                for idx in 1..<originalPoints.count { path.addLine(to: originalPoints[idx]) }
                path.close()
                return path
            } else {
                let rect = CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y)); return UIBezierPath(rect: rect)
            }
        case .circle:
            let rect = CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y)); return UIBezierPath(ovalIn: rect)
        default: return baseLine(p1,p2)
        }
    }

    private func baseLine(_ p1: CGPoint, _ p2: CGPoint) -> UIBezierPath {
        let p = UIBezierPath(); p.move(to: p1); p.addLine(to: p2); return p
    }

    private func arrowPath(_ p1: CGPoint, _ p2: CGPoint) -> UIBezierPath {
        let angle = atan2(p2.y - p1.y, p2.x - p1.x); let len: CGFloat = 10; let ang: CGFloat = .pi/6
        let p3 = CGPoint(x: p2.x - len * cos(angle - ang), y: p2.y - len * sin(angle - ang))
        let p4 = CGPoint(x: p2.x - len * cos(angle + ang), y: p2.y - len * sin(angle + ang))
        let path = UIBezierPath(); path.move(to: p1); path.addLine(to: p2); path.move(to: p3); path.addLine(to: p2); path.addLine(to: p4); return path
    }

    private func equalPath(_ p1: CGPoint, _ p2: CGPoint) -> UIBezierPath {
        let dy: CGFloat = 4
        let path = UIBezierPath(); path.move(to: p1); path.addLine(to: p2); path.move(to: CGPoint(x:p1.x,y:p1.y+dy)); path.addLine(to: CGPoint(x:p2.x,y:p2.y+dy)); return path
    }

    private func measurePath(_ p1: CGPoint, _ p2: CGPoint) -> UIBezierPath {
        let path = arrowPath(p1,p2); let reverse = arrowPath(p2,p1); path.append(reverse); return path
    }

    @objc private func handlePan(_ gr: UIPanGestureRecognizer) {
        guard let info = handles.first(where: { $0.view === gr.view }),
              let shapeId = activeShapeId, var draft = DraftManager.shared.currentDraft,
              let idx = draft.shapes.firstIndex(where: { $0.id == shapeId }),
              let sv = activeShapeView else { return }

        let translation = gr.translation(in: canvas)
        switch gr.state {
        case .began:
            // Take snapshot for undo before any geometry changes
            UndoRedoManager.shared.pushCurrentState()
            // Sync baseline points to latest model state in case the shape was moved before the resize starts
            originalPoints = draft.shapes[idx].points
            fallthrough
        case .changed:
            var newPoints = draft.shapes[idx].points
            let orig = originalPoints[info.pointIndex]
            newPoints[info.pointIndex] = CGPoint(x: orig.x + translation.x, y: orig.y + translation.y)
            // Update path visually
            let shapeType = ReportsModeViewModel.ShapeToolType(rawValue: draft.shapes[idx].kind) ?? .line
            if shapeType == .square && newPoints.count >= 4 {
                let path = UIBezierPath()
                path.move(to: newPoints[0])
                for i in 1..<4 { path.addLine(to: newPoints[i]) }
                path.close()
                sv.updatePath(path)
            } else if newPoints.count >= 2 {
                let path = path(for: shapeType, p1: newPoints[0], p2: newPoints[1])
                sv.updatePath(path)
            }
            // Update all handle positions so they track the exact geometry during the drag
            for h in handles {
                let point = newPoints[h.pointIndex]
                h.view.center = sv.convert(point, from: canvas)
            }
        case .ended, .cancelled:
            // Commit new points
            var newPoints = draft.shapes[idx].points
            let orig = originalPoints[info.pointIndex]
            newPoints[info.pointIndex] = CGPoint(x: orig.x + translation.x, y: orig.y + translation.y)
            draft.shapes[idx].points = newPoints
            DraftManager.shared.currentDraft = draft
            try? LocalDraftStore.shared.save(draft)
            // Reset originals for further drags
            originalPoints = newPoints
            // Update all handle positions within shapeView
            for h in handles {
                h.view.center = sv.convert(newPoints[h.pointIndex], from: canvas)
            }
        default: break
        }
    }

    /// Adds two handles (top & bottom) on the circle path rather than bounding-box corners.
    private func addCircleHandles(for shape: ShapeModel, in shapeView: ShapeView) {
        guard let cv = canvas else { return }
        // Expect exactly 2 points representing opposing corners of bounding square
        guard shape.points.count >= 2 else { return }
        let p1 = shape.points[0]
        let p2 = shape.points[1]
        let center = CGPoint(x: (p1.x+p2.x)/2, y: (p1.y+p2.y)/2)
        let radius = max(abs(p2.x-p1.x), abs(p2.y-p1.y)) / 2

        // Top and bottom points on circumference
        let top = CGPoint(x: center.x, y: center.y - radius)
        let bottom = CGPoint(x: center.x, y: center.y + radius)

        let positions = [top,bottom]
        for (idx,pos) in positions.enumerated() {
            let h = makeHandle()
            h.center = shapeView.convert(pos, from: cv)
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleCirclePan(_:)))
            h.addGestureRecognizer(pan)
            shapeView.addSubview(h)
            handles.append(HandleInfo(view: h, pointIndex: idx)) // use idx 0 for top, 1 for bottom special case
        }
    }

    /// Pan handler dedicated to circle handles – idx 0 = top, 1 = bottom.
    @objc private func handleCirclePan(_ gr: UIPanGestureRecognizer) {
        guard let info = handles.first(where: { $0.view === gr.view }),
              let shapeId = activeShapeId, var draft = DraftManager.shared.currentDraft,
              let idx = draft.shapes.firstIndex(where: { $0.id == shapeId }),
              let sv = activeShapeView else { return }

        guard let cv = canvas else { return }
        let translation = gr.translation(in: cv)

        switch gr.state {
        case .began:
            UndoRedoManager.shared.pushCurrentState()
            originalPoints = draft.shapes[idx].points
            fallthrough
        case .changed:
            var newPoints = draft.shapes[idx].points
            guard newPoints.count >= 2 else { return }
            let p1 = newPoints[0]
            let p2 = newPoints[1]
            let center = CGPoint(x: (p1.x+p2.x)/2, y: (p1.y+p2.y)/2)

            // Determine new radius based on which handle is dragged
            var radius: CGFloat
            if info.pointIndex == 0 { // top handle
                let newTopY = center.y - ((center.y - (p1.y)) + translation.y) // p1.y may not be top originally
                radius = center.y - (newTopY)
            } else {
                let newBottomY = center.y + ((p2.y - center.y) + translation.y)
                radius = newBottomY - center.y
            }
            radius = max(radius, 4) // minimal size

            // Recompute bounding square using new radius
            let newP1 = CGPoint(x: center.x - radius, y: center.y - radius)
            let newP2 = CGPoint(x: center.x + radius, y: center.y + radius)
            newPoints[0] = newP1
            newPoints[1] = newP2

            let path = UIBezierPath(ovalIn: CGRect(x: newP1.x, y: newP1.y, width: radius*2, height: radius*2))
            sv.updatePath(path)

            // Update handles positions
            let top = CGPoint(x: center.x, y: center.y - radius)
            let bottom = CGPoint(x: center.x, y: center.y + radius)
            handles[0].view.center = sv.convert(top, from: cv)
            handles[1].view.center = sv.convert(bottom, from: cv)
        case .ended, .cancelled:
            var newPoints = draft.shapes[idx].points
            guard newPoints.count >= 2 else { return }
            let p1 = newPoints[0]
            let p2 = newPoints[1]
            let center = CGPoint(x: (p1.x+p2.x)/2, y: (p1.y+p2.y)/2)
            let radius = abs(p2.x - center.x)
            let newP1 = CGPoint(x: center.x - radius, y: center.y - radius)
            let newP2 = CGPoint(x: center.x + radius, y: center.y + radius)
            newPoints[0] = newP1
            newPoints[1] = newP2

            draft.shapes[idx].points = newPoints
            DraftManager.shared.currentDraft = draft
            try? LocalDraftStore.shared.save(draft)
            originalPoints = newPoints
            // Reposition handles after commit
            handles[0].view.center = sv.convert(CGPoint(x: center.x, y: center.y - radius), from: cv)
            handles[1].view.center = sv.convert(CGPoint(x: center.x, y: center.y + radius), from: cv)
        default: break
        }
    }
} 