/// ShapeView.swift
/// ---------------
/// Lightweight `UIView` that renders a single `ShapeModel` and hosts the annotation button.
/// Adds annotation disclosure button at top-right and exposes `pathLayer` for hit-testing / editing.

import UIKit
import SwiftUI

public final class ShapeView: UIView {
    // MARK: - Public
    public let shapeId: UUID
    public let pathLayer: CAShapeLayer = CAShapeLayer()

    /// Raw `kind` value from `ShapeModel` (e.g. "line", "square") so that we can
    /// tweak the UI per–shape-type (positioning, etc.).
    private let shapeKind: String
    private let projectId: UUID

    // MARK: - Init
    public init(shape: ShapeModel, path: UIBezierPath, projectId: UUID) {
        self.shapeId = shape.id
        self.projectId = projectId
        self.shapeKind = shape.kind
        super.init(frame: path.bounds)
        commonInit(shape: shape, path: path)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Private
    private lazy var annotationButton: UIButton = {
        let btn = UIButton(type: .system)

        // Configure symbol image – filled doc symbol tinted blue
        var config = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        let image = UIImage(systemName: "doc.fill", withConfiguration: config)
        btn.setImage(image, for: .normal)
        btn.tintColor = .systemBlue

        // White circular background
        btn.backgroundColor = .white
        btn.layer.cornerRadius = 16 // will be updated in layout
        btn.layer.masksToBounds = false

        // Shadow for better visibility against busy backgrounds
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOpacity = 0.2
        btn.layer.shadowRadius = 2
        btn.layer.shadowOffset = CGSize(width: 0, height: 1)

        btn.addTarget(self, action: #selector(handleAnnotate), for: .touchUpInside)
        return btn
    }()

    private func commonInit(shape: ShapeModel, path: UIBezierPath) {
        // Offset path into local coords
        let translated = path.copy() as! UIBezierPath
        translated.apply(CGAffineTransform(translationX: -path.bounds.origin.x, y: -path.bounds.origin.y))

        pathLayer.path = translated.cgPath
        applyStyle(shape.style)
        layer.addSublayer(pathLayer)
    }

    public func applyStyle(_ style: ShapeStyle) {
        pathLayer.strokeColor = UIColor(style.strokeColor).cgColor

        // Determine fill color/pattern
        let baseColor: Color? = style.fillColor ?? (style.fillPattern == .solid ? nil : style.strokeColor)
        if let fill = baseColor {
            switch style.fillPattern {
            case .solid:
                pathLayer.fillColor = UIColor(fill).cgColor
            default:
                let img = PatternGenerator.image(for: style.fillPattern, color: UIColor(fill))
                pathLayer.fillColor = UIColor(patternImage: img).cgColor
            }
        } else {
            pathLayer.fillColor = UIColor.clear.cgColor
        }
        pathLayer.lineWidth = style.lineWidth
        switch style.strokePattern {
        case .solid:
            pathLayer.lineDashPattern = nil
        case .dashed:
            pathLayer.lineDashPattern = [NSNumber(value: Float(style.lineWidth * 3)), NSNumber(value: Float(style.lineWidth * 2))]
        case .dotted:
            pathLayer.lineDashPattern = [NSNumber(value: Float(style.lineWidth)), NSNumber(value: Float(style.lineWidth * 2))]
        }

        pathLayer.opacity = Float(style.opacity)
    }

    public func updatePath(_ path: UIBezierPath) {
        // Offset like in init
        let translated = path.copy() as! UIBezierPath
        translated.apply(CGAffineTransform(translationX: -path.bounds.origin.x, y: -path.bounds.origin.y))
        pathLayer.path = translated.cgPath
        // Resize frame to new bounds
        self.frame = path.bounds
        setNeedsLayout()
    }

    // MARK: - Layout
    public override func layoutSubviews() {
        super.layoutSubviews()
    }

    // MARK: - Annotation
    @objc private func handleAnnotate() {
        // Resolve current blueprint (page) id via FileSelectionManager to link annotation correctly
        let pageId = FileSelectionManager.shared.getLastOpenedFileId(for: projectId)
        let annotation = AnnotationModel(shapeId: shapeId, pageId: pageId, text: "")
        DraftManager.shared.add(annotation: annotation)
        NotificationCenter.default.post(name: NotificationNames.openAnnotation, object: nil, userInfo: ["annotation": annotation])
    }

    // MARK: - Editing state
    /// Hide or show the annotation button when the associated shape enters/leaves edit mode.
    public func setAnnotationHidden(_ hidden: Bool) {
        annotationButton.isHidden = hidden
    }
} 