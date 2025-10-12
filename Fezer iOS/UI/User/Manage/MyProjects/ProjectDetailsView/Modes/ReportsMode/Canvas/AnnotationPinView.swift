/// AnnotationPinView.swift
/// ----------------------
/// Visual representation of an `AnnotationPin` on the canvas.
/// Provides drag to reposition and tap to open annotation sheet.

import UIKit

final class AnnotationPinView: UIView {
    // MARK: - Public
    let pinId: UUID
    private(set) var pin: AnnotationPin

    // Callback closures
    var onMoved: ((CGPoint) -> Void)?
    var onTapped: (() -> Void)?

    // MARK: - Init
    init(pin: AnnotationPin) {
        self.pinId = pin.id
        self.pin = pin
        super.init(frame: CGRect(x: pin.x, y: pin.y, width: 32, height: 32))
        commonInit()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    // MARK: - Private UI
    private lazy var iconView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        let img = UIImage(systemName: "doc.fill", withConfiguration: config)?.withRenderingMode(.alwaysTemplate)
        let iv = UIImageView(image: img)
        iv.tintColor = .systemBlue
        return iv
    }()

    private func commonInit() {
        backgroundColor = .white
        layer.cornerRadius = 16
        layer.masksToBounds = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 2
        layer.shadowOffset = CGSize(width: 0, height: 1)

        addSubview(iconView)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        // Gestures
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tap)
        tap.require(toFail: pan)
    }

    // MARK: - Gesture handlers
    private var dragStart: CGPoint = .zero
    @objc private func handlePan(_ gr: UIPanGestureRecognizer) {
        switch gr.state {
        case .began:
            dragStart = center
        case .changed:
            let translation = gr.translation(in: superview)
            center = CGPoint(x: dragStart.x + translation.x, y: dragStart.y + translation.y)
        case .ended, .cancelled:
            // Notify new position
            onMoved?(center)
        default:
            break
        }
    }

    @objc private func handleTap() {
        onTapped?()
    }

    // MARK: - Update
    func updatePosition(_ point: CGPoint) {
        frame.origin = CGPoint(x: point.x - frame.width/2, y: point.y - frame.height/2)
    }
}