import UIKit

final class ResizeHandleView: UIView {
    private let knob = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func commonInit() {
        isUserInteractionEnabled = true
        backgroundColor = .clear

        knob.backgroundColor = .white
        knob.layer.borderColor = UIColor.systemBlue.cgColor
        knob.layer.borderWidth = 2
        knob.layer.cornerRadius = 7
        knob.isUserInteractionEnabled = false // touches handled by outer view
        knob.translatesAutoresizingMaskIntoConstraints = false
        addSubview(knob)

        let knobSize: CGFloat = 14
        NSLayoutConstraint.activate([
            knob.widthAnchor.constraint(equalToConstant: knobSize),
            knob.heightAnchor.constraint(equalToConstant: knobSize),
            knob.centerXAnchor.constraint(equalTo: centerXAnchor),
            knob.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    // Expand touchable area to at least 44×44 while keeping visual knob small
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let minHit: CGFloat = 44
        let dx = max(minHit - bounds.width, 0) / 2
        let dy = max(minHit - bounds.height, 0) / 2
        let largerBounds = bounds.insetBy(dx: -dx, dy: -dy)
        return largerBounds.contains(point)
    }
} 