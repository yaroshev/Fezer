import Foundation
import UIKit
import PDFKit
import ImageIO

final class AttachmentPreviewCache {
    static let shared = AttachmentPreviewCache()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let ioQueue = DispatchQueue(label: "fezer.attachmentPreviewCache.io", qos: .utility)
    private let fileManager = FileManager.default

    private init() {
        memoryCache.totalCostLimit = 64 * 1024 * 1024
    }

    /// Checklist/task attachment stored as `ObjectRecord` (type attachment / drawing).
    func thumbnail(for attachment: ObjectRecord, previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        guard let fp = attachment.filePath, let ft = attachment.fileType else { return nil }
        let bridge = TaskAttachment(
            id: attachment.id,
            taskId: attachment.id,
            fileName: attachment.fileName ?? "",
            filePath: fp,
            fileType: ft,
            fileSize: Int64(attachment.fileSize ?? 0),
            uploadedBy: attachment.createdBy ?? attachment.id,
            description: nil,
            createdAt: attachment.createdAt
        )
        return await thumbnail(for: bridge, previewURL: previewURL, targetSize: targetSize)
    }

    func thumbnail(for attachment: TaskAttachment, previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        let key = cacheKey(filePath: attachment.filePath, size: targetSize)
        if let cached = memoryCache.object(forKey: key as NSString) { return cached }
        if let disk = loadFromDisk(key: key) {
            memoryCache.setObject(disk, forKey: key as NSString, cost: disk.diskCost)
            return disk
        }

        let result: UIImage?
        if attachment.fileType.lowercased().contains("pdf") {
            result = await generatePDFThumbnail(previewURL: previewURL, targetSize: targetSize)
        } else if attachment.fileType.lowercased().contains("image") || isPublicImageUTI(attachment.fileType) {
            result = await generateImageThumbnail(previewURL: previewURL, targetSize: targetSize)
        } else {
            result = nil
        }

        if let image = result {
            memoryCache.setObject(image, forKey: key as NSString, cost: image.diskCost)
            saveToDisk(image: image, key: key)
        }
        return result
    }

    func remove(forFilePath filePath: String) {
        let prefix = sanitized(filePath) + "_"
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let dir = self.cacheDirectory()
            if let files = try? self.fileManager.contentsOfDirectory(atPath: dir.path) {
                for name in files where name.hasPrefix(prefix) {
                    let url = dir.appendingPathComponent(name)
                    try? self.fileManager.removeItem(at: url)
                }
            }
        }
    }

    // MARK: - Image/PDF decoding
    private func generateImageThumbnail(previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        guard let url = previewURL else { return nil }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            if let mimeType = response.mimeType?.lowercased(), mimeType.hasPrefix("image/") == false {
                return nil
            }
            if let src = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(src) > 0 {
                let screenScale = await UIScreen.main.scale
                let maxPixel = Int(max(targetSize.width, targetSize.height) * screenScale)
                let options: [NSString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let cgThumb = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
                    return UIImage(cgImage: cgThumb)
                }
            }
            return UIImage(data: data)
        } catch { return nil }
    }

    private func generatePDFThumbnail(previewURL: URL?, targetSize: CGSize) async -> UIImage? {
        guard let url = previewURL else { return nil }
        if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
            let scale = await UIScreen.main.scale
            let size = CGSize(width: targetSize.width * scale, height: targetSize.height * scale)
            return page.thumbnail(of: size, for: .mediaBox)
        }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            if let doc = PDFDocument(data: data), let page = doc.page(at: 0) {
                let scale = await UIScreen.main.scale
                let size = CGSize(width: targetSize.width * scale, height: targetSize.height * scale)
                return page.thumbnail(of: size, for: .mediaBox)
            }
        } catch { }
        return nil
    }

    // MARK: - Helpers
    private func isPublicImageUTI(_ type: String) -> Bool {
        let t = type.lowercased()
        return t.contains("public.jpeg") || t.contains("public.png") || t.contains("public.heic") || t.contains("public.heif") || t.contains("public.tiff") || t.contains("com.microsoft.bmp") || t.contains("com.compuserve.gif")
    }

    private func cacheKey(filePath: String, size: CGSize) -> String {
        let base = sanitized(filePath)
        let w = Int(size.width.rounded())
        let h = Int(size.height.rounded())
        return "\(base)_\(w)x\(h)"
    }

    private func sanitized(_ path: String) -> String {
        path.replacingOccurrences(of: "/", with: "_")
    }

    private func cacheDirectory() -> URL {
        let urls = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        let dir = urls[0].appendingPathComponent("AttachmentPreviews", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func loadFromDisk(key: String) -> UIImage? {
        let url = cacheDirectory().appendingPathComponent(key + ".jpg")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    private func saveToDisk(image: UIImage, key: String) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let url = self.cacheDirectory().appendingPathComponent(key + ".jpg")
            if let data = image.jpegData(compressionQuality: 0.85) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}

extension UIImage {
    var diskCost: Int { Int(size.width * size.height * scale * scale) }
}
