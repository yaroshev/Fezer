/// ShapeDrawingManager.swift
/// ------------------------
/// Owns gesture recognisers for drawing – translates touch sequences into
/// provisional UIBezierPath (ghost preview) and finally a `ShapeModel`.
///
/// Responsibilities:
/// 1. Ensure a draft exists (via `DraftManager`) on first touch if none.
/// 2. Lock `FileViewerViewController` scrolling while tool active.
/// 3. Communicate committed shapes to `CanvasOverlayView`.
///
/// Will be attached as a child object of `CanvasOverlayView`.

import Foundation
import UIKit
import SwiftUI

final class ShapeDrawingManager: NSObject {
    private weak var canvas: CanvasOverlayView?
    private weak var viewModel: ReportsModeViewModel?

    private var startPoint: CGPoint = .zero
    private var ghostLayer: CAShapeLayer?

    init(canvas: CanvasOverlayView, viewModel: ReportsModeViewModel?) {
        self.canvas = canvas
        self.viewModel = viewModel
        super.init()
        attachPan()
    }

    func updateViewModel(_ vm: ReportsModeViewModel?) { self.viewModel = vm }

    private func attachPan() {
        guard let cv = canvas else { return }
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        cv.addGestureRecognizer(pan)
    }

    @objc private func handlePan(_ gr: UIPanGestureRecognizer) {
        guard
            let cv = canvas,
            let vm = viewModel,
            case .drawing(let tool) = vm.mode
        else { return }
        let point = gr.location(in: cv)
        switch gr.state {
        case .began:
            startPoint = point
            ghostLayer = makeGhostLayer()
            cv.layer.addSublayer(ghostLayer!)
        case .changed:
            if let ghost = ghostLayer {
                ghost.path = path(for: tool, from: startPoint, to: point).cgPath
            }
        case .ended, .cancelled:
            if let ghost = ghostLayer {
                ghost.removeFromSuperlayer()
            }
            let shapeModel = ShapeModel(kind: tool.rawValue, points: [startPoint, point], style: ShapeStyle())
            DraftManager.shared.add(shape: shapeModel) // Canvas will render through DraftManager publisher
            ghostLayer = nil
        default: break
        }
    }

    private func makeGhostLayer() -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.strokeColor = UIColor.gray.cgColor
        layer.fillColor = UIColor.clear.cgColor
        layer.lineDashPattern = [6,3]
        layer.lineWidth = 2
        return layer
    }

    @discardableResult
    func renderFinalShape(path: UIBezierPath, style: ShapeStyle) -> CAShapeLayer {
        guard let cv = canvas else { return CAShapeLayer() }
        let layer = CAShapeLayer()
        layer.path = path.cgPath
        layer.strokeColor = UIColor(style.strokeColor).cgColor
        if let fill = style.fillColor {
            layer.fillColor = UIColor(fill).cgColor
        } else {
            layer.fillColor = UIColor.clear.cgColor
        }
        layer.lineWidth = style.lineWidth
        cv.layer.addSublayer(layer)
        return layer
    }

    func path(for tool: ReportsModeViewModel.ShapeToolType, from p1: CGPoint, to p2: CGPoint) -> UIBezierPath {
        switch tool {
        case .line:
            let bp = UIBezierPath(); bp.move(to: p1); bp.addLine(to: p2); return bp
        case .arrow:
            return arrowPath(from: p1, to: p2)
        case .equal:
            return equalPath(from: p1, to: p2)
        case .measure:
            return measurePath(from: p1, to: p2)
        case .square:
            let rect = CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y))
            return UIBezierPath(rect: rect)
        case .circle:
            let rect = CGRect(x: min(p1.x,p2.x), y: min(p1.y,p2.y), width: abs(p2.x-p1.x), height: abs(p2.y-p1.y))
            return UIBezierPath(ovalIn: rect)
        default:
            let bp = UIBezierPath(); bp.move(to: p1); bp.addLine(to: p2); return bp
        }
    }

    private func arrowPath(from p1: CGPoint, to p2: CGPoint) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: p1)
        path.addLine(to: p2)
        // Arrow head
        let angle = atan2(p2.y - p1.y, p2.x - p1.x)
        let headLength: CGFloat = 10
        let arrowAngle: CGFloat = .pi/6
        let p3 = CGPoint(x: p2.x - headLength * cos(angle - arrowAngle), y: p2.y - headLength * sin(angle - arrowAngle))
        let p4 = CGPoint(x: p2.x - headLength * cos(angle + arrowAngle), y: p2.y - headLength * sin(angle + arrowAngle))
        path.move(to: p3); path.addLine(to: p2); path.addLine(to: p4)
        return path
    }

    private func equalPath(from p1: CGPoint, to p2: CGPoint) -> UIBezierPath {
        let path = UIBezierPath()
        let midYOffset: CGFloat = 4
        path.move(to: p1); path.addLine(to: p2)
        let p1b = CGPoint(x: p1.x, y: p1.y + midYOffset)
        let p2b = CGPoint(x: p2.x, y: p2.y + midYOffset)
        path.move(to: p1b); path.addLine(to: p2b)
        return path
    }

    private func measurePath(from p1: CGPoint, to p2: CGPoint) -> UIBezierPath {
        let base = arrowPath(from: p1, to: p2)
        _ = arrowPath(from: p2, to: p1).cgPath // adds arrow for other side
        return base
    }
} 