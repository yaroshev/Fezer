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
        guard let cv = canvas, let draft = DraftManager.shared.currentDraft,
              let shape = draft.shapes.first(where: { $0.id == shapeId }) else { return }
        originalPoints = shape.points
        // Create handle for each point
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
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 14))
        v.backgroundColor = .white
        v.layer.borderColor = UIColor.systemBlue.cgColor
        v.layer.borderWidth = 2
        v.layer.cornerRadius = 7
        v.isUserInteractionEnabled = true
        return v
    }

    private func path(for type: ReportsModeViewModel.ShapeToolType, p1: CGPoint, p2: CGPoint) -> UIBezierPath {
        switch type {
        case .line: return baseLine(p1,p2)
        case .arrow: return arrowPath(p1,p2)
        case .equal: return equalPath(p1,p2)
        case .measure: return measurePath(p1,p2)
        case .square:
            let rect = CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y)); return UIBezierPath(rect: rect)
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
            // Sync baseline points to latest model state in case the shape was moved before the resize starts
            originalPoints = draft.shapes[idx].points
            fallthrough
        case .changed:
            var newPoints = draft.shapes[idx].points
            let orig = originalPoints[info.pointIndex]
            newPoints[info.pointIndex] = CGPoint(x: orig.x + translation.x, y: orig.y + translation.y)
            // Update path visually
            if newPoints.count >= 2 {
                let path = path(for: ReportsModeViewModel.ShapeToolType(rawValue: draft.shapes[idx].kind) ?? .line, p1: newPoints[0], p2: newPoints[1])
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
} 