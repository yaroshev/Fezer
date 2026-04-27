import UIKit
import SwiftUI

/// Simple generator producing small tiled images used for CAShapeLayer fill patterns.
/// For performance, generated images are cached in-memory.
struct PatternGenerator {
    private static var cache: [String: UIImage] = [:]

    static func image(for pattern: FillPattern, color: UIColor) -> UIImage {
        let key = cacheKey(for: pattern, color: color)
        if let cached = cache[key] { return cached }
        let size = CGSize(width: 8, height: 8)
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        guard let ctx = UIGraphicsGetCurrentContext() else {
            return UIImage()
        }
        ctx.setFillColor(UIColor.clear.cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(1)
        switch pattern {
        case .solid:
            ctx.setFillColor(color.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
        case .hatch45:
            ctx.move(to: CGPoint(x: 0, y: 8))
            ctx.addLine(to: CGPoint(x: 8, y: 0))
            ctx.strokePath()
        case .crossHatch:
            ctx.move(to: CGPoint(x: 0, y: 4))
            ctx.addLine(to: CGPoint(x: 8, y: 4))
            ctx.move(to: CGPoint(x: 4, y: 0))
            ctx.addLine(to: CGPoint(x: 4, y: 8))
            ctx.strokePath()
        case .dots:
            ctx.setFillColor(color.cgColor)
            ctx.addEllipse(in: CGRect(x: 3, y: 3, width: 2, height: 2))
            ctx.fillPath()
        }

        let img = UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
        UIGraphicsEndImageContext()
        cache[key] = img
        return img
    }

    private static func cacheKey(for pattern: FillPattern, color: UIColor) -> String {
        guard let components = color.cgColor.components else { return pattern.rawValue }
        let compStr = components.map { String(format: "%0.3f", $0) }.joined(separator: "-")
        return pattern.rawValue + "_" + compStr
    }
} 