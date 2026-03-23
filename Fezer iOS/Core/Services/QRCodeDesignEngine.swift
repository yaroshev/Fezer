import UIKit
import CoreImage.CIFilterBuiltins

/// Renders styled QR codes with custom module shapes, eye patterns,
/// colors, labels, logos, and borders. Works alongside QRCodeService
/// which handles URL encoding and basic generation.
enum QRCodeDesignEngine {

    // MARK: - Matrix Extraction

    /// Extracts the boolean module matrix from a QR-encoded string.
    /// Each element is `true` for a dark module, `false` for light.
    /// The quiet zone is trimmed so indices map directly to finder patterns.
    static func extractModuleMatrix(from string: String) -> [[Bool]]? {
        guard let stringData = string.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(stringData, forKey: "inputMessage")
        filter.setValue("H", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage else { return nil }

        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }

        let w = cgImage.width, h = cgImage.height
        guard w > 0, h > 0, w == h else { return nil }

        guard let pixelData = cgImage.dataProvider?.data else { return nil }
        let ptr = CFDataGetBytePtr(pixelData)!
        let bpp = cgImage.bitsPerPixel / 8
        let bpr = cgImage.bytesPerRow

        var matrix = [[Bool]](repeating: [Bool](repeating: false, count: w), count: h)
        for y in 0..<h {
            for x in 0..<w {
                matrix[y][x] = ptr[y * bpr + x * bpp] == 0
            }
        }
        return trimQuietZone(matrix)
    }

    private static func trimQuietZone(_ matrix: [[Bool]]) -> [[Bool]] {
        guard !matrix.isEmpty else { return matrix }
        var minX = matrix[0].count, maxX = 0, minY = matrix.count, maxY = 0
        for y in matrix.indices {
            for x in matrix[y].indices where matrix[y][x] {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard minX <= maxX, minY <= maxY else { return matrix }
        return (minY...maxY).map { y in Array(matrix[y][minX...maxX]) }
    }

    // MARK: - Eye Detection

    private static func isEyeModule(x: Int, y: Int, size: Int) -> Bool {
        (x < 7 && y < 7) || (x >= size - 7 && y < 7) || (x < 7 && y >= size - 7)
    }

    private struct Eye { let originX: Int; let originY: Int }

    private static func eyes(for size: Int) -> [Eye] {
        [Eye(originX: 0, originY: 0),
         Eye(originX: size - 7, originY: 0),
         Eye(originX: 0, originY: size - 7)]
    }

    // MARK: - Render

    /// Renders a fully styled QR code label image.
    ///
    /// - Parameters:
    ///   - matrix: Boolean module grid from `extractModuleMatrix`.
    ///   - style: Visual configuration (shapes, colors, labels, border).
    ///   - qrSize: Width/height of the QR code area in points.
    ///   - itemName: Optional item name shown below the QR.
    ///   - itemCode: Optional code string shown below the name.
    static func render(
        matrix: [[Bool]],
        style: QRDesignStyle,
        qrSize: CGFloat,
        itemName: String? = nil,
        itemCode: String? = nil
    ) -> UIImage? {
        let n = matrix.count
        guard n > 0 else { return nil }
        let ms = qrSize / CGFloat(n)
        let pad = max(ms * 4, 16)
        let bw = style.showBorder ? style.borderWidth : 0

        let hasTopLabel    = style.showLabel && style.labelPosition == .top
        let hasBottomLabel = style.showLabel && style.labelPosition == .bottom
        let hasName = style.showItemName && (itemName?.isEmpty == false)
        let hasCode = style.showItemCode && (itemCode?.isEmpty == false)
        let hasBottomContent = hasBottomLabel || hasName || hasCode

        // Vertical layout pass
        var layoutY: CGFloat = bw + pad
        if hasTopLabel { layoutY += 28 + 4 }
        let qrY = layoutY
        layoutY += qrSize
        if hasBottomContent { layoutY += 8 }
        if hasBottomLabel { layoutY += 28 + 4 }
        if hasName { layoutY += 20 }
        if hasName && hasCode { layoutY += 2 }
        if hasCode { layoutY += 16 }
        layoutY += pad + bw

        let totalW = qrSize + (pad + bw) * 2
        let totalH = layoutY
        let qrX = pad + bw
        let fullRect = CGRect(x: 0, y: 0, width: totalW, height: totalH)

        let centered: NSMutableParagraphStyle = {
            let p = NSMutableParagraphStyle()
            p.alignment = .center
            p.lineBreakMode = .byTruncatingTail
            return p
        }()

        let renderer = UIGraphicsImageRenderer(size: fullRect.size)
        return renderer.image { ctx in
            let gc = ctx.cgContext
            let bgPath = UIBezierPath(roundedRect: fullRect, cornerRadius: style.outerCornerRadius)

            gc.saveGState()
            bgPath.addClip()

            // Background fill
            style.backgroundColor.setFill()
            UIRectFill(fullRect)

            // Top label
            var cursorY = bw + pad
            if hasTopLabel {
                drawLabelText(style.labelText, at: cursorY, width: totalW,
                              inset: pad + bw, color: style.foregroundColor, para: centered)
                cursorY += 28 + 4
            }

            // Data modules (skip eye regions)
            style.foregroundColor.setFill()
            for y in 0..<n {
                for x in 0..<n where matrix[y][x] && !isEyeModule(x: x, y: y, size: n) {
                    let rect = CGRect(x: qrX + CGFloat(x) * ms,
                                      y: qrY + CGFloat(y) * ms,
                                      width: ms, height: ms)
                    drawModuleShape(in: rect, shape: style.moduleShape)
                }
            }

            // Eyes (finder patterns)
            for eye in eyes(for: n) {
                let ox = qrX + CGFloat(eye.originX) * ms
                let oy = qrY + CGFloat(eye.originY) * ms
                let outer = CGRect(x: ox, y: oy, width: 7 * ms, height: 7 * ms)
                let hole  = outer.insetBy(dx: ms, dy: ms)
                let inner = CGRect(x: ox + 2 * ms, y: oy + 2 * ms, width: 3 * ms, height: 3 * ms)

                style.effectiveEyeColor.setFill()
                drawEyeShape(in: outer, style: style.eyeOuterStyle)
                style.backgroundColor.setFill()
                drawEyeShape(in: hole, style: style.eyeOuterStyle)
                style.effectiveEyeColor.setFill()
                drawEyeShape(in: inner, style: style.eyeInnerStyle)
            }

            // Logo overlay
            if style.showLogo, let logo = UIImage(named: "FezerLogoTransparentBlue") {
                let lSize = qrSize * 0.26
                let lRect = CGRect(x: qrX + (qrSize - lSize) / 2,
                                   y: qrY + (qrSize - lSize) / 2,
                                   width: lSize, height: lSize)
                let bgInset = lSize * 0.12
                let bgRect = lRect.insetBy(dx: -bgInset, dy: -bgInset)
                style.backgroundColor.setFill()
                UIBezierPath(roundedRect: bgRect, cornerRadius: bgRect.width * 0.2).fill()
                logo.draw(in: lRect)
            }

            // Bottom content
            cursorY = qrY + qrSize
            if hasBottomContent { cursorY += 8 }

            if hasBottomLabel {
                drawLabelText(style.labelText, at: cursorY, width: totalW,
                              inset: pad + bw, color: style.foregroundColor, para: centered)
                cursorY += 28 + 4
            }

            if hasName, let name = itemName {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                    .foregroundColor: style.foregroundColor,
                    .paragraphStyle: centered
                ]
                (name as NSString).draw(
                    in: CGRect(x: pad + bw, y: cursorY, width: totalW - (pad + bw) * 2, height: 20),
                    withAttributes: attrs)
                cursorY += 20
                if hasCode { cursorY += 2 }
            }

            if hasCode, let code = itemCode {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9, weight: .regular),
                    .foregroundColor: style.foregroundColor.withAlphaComponent(0.5),
                    .paragraphStyle: centered
                ]
                (code as NSString).draw(
                    in: CGRect(x: pad + bw, y: cursorY, width: totalW - (pad + bw) * 2, height: 16),
                    withAttributes: attrs)
            }

            gc.restoreGState()

            // Border
            if style.showBorder {
                let borderRect = fullRect.insetBy(dx: bw / 2, dy: bw / 2)
                let borderPath = UIBezierPath(
                    roundedRect: borderRect,
                    cornerRadius: max(0, style.outerCornerRadius - bw / 2))
                style.borderColor.setStroke()
                borderPath.lineWidth = bw
                borderPath.stroke()
            }
        }
    }

    // MARK: - Shape Helpers

    private static func drawModuleShape(in rect: CGRect, shape: QRModuleShape) {
        switch shape {
        case .square:
            UIBezierPath(rect: rect).fill()
        case .roundedSquare:
            UIBezierPath(roundedRect: rect, cornerRadius: rect.width * 0.32).fill()
        case .circle:
            UIBezierPath(ovalIn: rect.insetBy(dx: rect.width * 0.05, dy: rect.height * 0.05)).fill()
        }
    }

    private static func drawEyeShape(in rect: CGRect, style: QREyeStyle) {
        switch style {
        case .square:
            UIBezierPath(rect: rect).fill()
        case .rounded:
            UIBezierPath(roundedRect: rect, cornerRadius: rect.width * 0.27).fill()
        case .circle:
            UIBezierPath(ovalIn: rect).fill()
        }
    }

    private static func drawLabelText(
        _ text: String, at y: CGFloat, width: CGFloat,
        inset: CGFloat, color: UIColor, para: NSParagraphStyle
    ) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11, weight: .heavy),
            .foregroundColor: color,
            .kern: 1.8 as NSNumber,
            .paragraphStyle: para
        ]
        (text.uppercased() as NSString).draw(
            in: CGRect(x: inset, y: y + 6, width: width - inset * 2, height: 22),
            withAttributes: attrs)
    }

    // MARK: - Contrast Check

    /// Returns `true` when foreground/background have enough luminance
    /// difference for reliable QR scanning.
    static func hasGoodContrast(foreground: UIColor, background: UIColor) -> Bool {
        func lum(_ c: UIColor) -> CGFloat {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c.getRed(&r, green: &g, blue: &b, alpha: &a)
            return 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        return abs(lum(foreground) - lum(background)) > 0.25
    }
}
