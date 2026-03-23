import Foundation
import UIKit
import CoreImage.CIFilterBuiltins

// MARK: - QR Code Service

/// Central service for Fezer QR code generation and URL handling.
/// Encodes URLs so the native Camera app opens Fezer when scanning.
enum QRCodeService {
    static let baseURL = "https://fezer.app"
    static let scanPath = "/scan"

    /// URL that opens Fezer's scanner when scanned by the native Camera app.
    static func url(for code: String) -> URL {
        var components = URLComponents(string: baseURL)!
        components.path = scanPath
        components.queryItems = [URLQueryItem(name: "code", value: code)]
        return components.url!
    }

    /// Extracts the tool/bundle/supply code from a Fezer scan URL.
    /// Supports: https://fezer.app/scan?code=TOOL-xxx, me.fezer://scan?code=TOOL-xxx
    static func extractCode(from url: URL) -> String? {
        // Universal link: https://fezer.app/scan?code=TOOL-xxx
        if let host = url.host, host.contains("fezer.app") {
            if url.path.hasSuffix("/scan"), let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
                return items.first(where: { $0.name == "code" })?.value?.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        // Custom scheme: me.fezer://scan?code=TOOL-xxx
        if url.scheme?.hasPrefix("me.fezer") == true, url.host == "scan" {
            return URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    /// Generates a QR code image encoding the Fezer scan URL for the given code.
    /// Use this for all display/print so the native Camera opens Fezer.
    static func generateImage(for code: String, size: CGFloat, includeLogo: Bool = true) -> UIImage? {
        let urlString = url(for: code).absoluteString
        guard let baseImage = generateRawQR(from: urlString, scale: 10) else { return nil }
        let scaled = scaleImage(baseImage, to: size)
        if includeLogo, let logo = UIImage(named: "FezerLogoTransparentBlue") {
            return overlayLogo(logo, on: scaled, cornerRadius: 0.2)
        }
        return scaled
    }

    /// Raw QR without logo (e.g. for very small sizes).
    static func generateImageRaw(for code: String, size: CGFloat) -> UIImage? {
        let urlString = url(for: code).absoluteString
        guard let baseImage = generateRawQR(from: urlString, scale: 10) else { return nil }
        return scaleImage(baseImage, to: size)
    }

    // MARK: - Private

    private static func generateRawQR(from string: String, scale: CGFloat) -> UIImage? {
        guard let data = string.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("H", forKey: "inputCorrectionLevel") // High error correction for logo overlay
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: scale, y: scale)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func scaleImage(_ image: UIImage, to size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: size, height: size))
        }
    }

    private static func overlayLogo(_ logo: UIImage, on qrImage: UIImage, cornerRadius: CGFloat) -> UIImage {
        let size = qrImage.size
        let logoFraction: CGFloat = 0.32
        let logoSize = size.width * logoFraction
        let logoRect = CGRect(
            x: (size.width - logoSize) / 2,
            y: (size.height - logoSize) / 2,
            width: logoSize,
            height: logoSize
        )
        let bgInset = logoSize * 0.08
        let bgRect = logoRect.insetBy(dx: -bgInset, dy: -bgInset)
        let radius = bgRect.width * cornerRadius

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            qrImage.draw(in: CGRect(origin: .zero, size: size))
            let path = UIBezierPath(roundedRect: bgRect, cornerRadius: radius)
            UIColor.white.setFill()
            path.fill()
            logo.draw(in: logoRect)
        }
    }
}
