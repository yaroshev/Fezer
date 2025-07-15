import UIKit

/// Renders image files (JPEG, PNG, etc.) into the `ViewfinderView`.
final class ImageRenderer: ViewfinderRenderer {
    private var imageView: UIImageView?
    private var task: URLSessionDataTask?
    private var imageSource: CGImageSource?
    private weak var container: ScrollableViewfinder?

    func render(in view: ScrollableViewfinder, with file: ProjectFile) {
        guard file.type == .image else { return }

        // Images should also fill the vertical space on initial load.
        view.fitMode = .coverHeight
        container = view

        let imageView = UIImageView(frame: view.bounds)
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = UIColor.systemBackground
        view.displayContent(imageView)
        self.imageView = imageView

        if file.url.isFileURL {
            // Local file – load on background queue with progressive decode
            DispatchQueue.global(qos: .userInitiated).async { [weak imageView] in
                // 1. Try memory-mapped file initialiser for small files
                if let data = try? Data(contentsOf: file.url, options: .mappedIfSafe),
                   data.count < 10 * 1024 * 1024 { // < 10MB
                    if let uiImage = UIImage(data: data) {
                        DispatchQueue.main.async { [weak self] in
                            imageView?.image = uiImage
                            self?.container?.updateContentSize(to: uiImage.size)
#if DEBUG
                            print("[ImageRenderer] Loaded image size: \(uiImage.size)")
#endif
                        }
                        return
                    }
                }

                // 2. Progressive loading for large files
                guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil) else { return }
                self.imageSource = source

                // Get dimensions upfront for better layout
                if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                   let width = properties[kCGImagePropertyPixelWidth] as? Int,
                   let height = properties[kCGImagePropertyPixelHeight] as? Int {
                    let size = CGSize(width: width, height: height)
                    DispatchQueue.main.async { [weak self] in
                        imageView?.frame = CGRect(origin: .zero, size: size)
                        self?.container?.updateContentSize(to: size)
                    }
                }

                // Load full image with downsampling if needed
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: false,
                    kCGImageSourceThumbnailMaxPixelSize: 4096 // Max texture size that's safe on most devices
                ]

                if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                    let uiImage = UIImage(cgImage: cgImage)
                    DispatchQueue.main.async { [weak self] in
                        imageView?.image = uiImage
                        self?.container?.updateContentSize(to: uiImage.size)
#if DEBUG
                        print("[ImageRenderer] Loaded image size: \(uiImage.size)")
#endif
                    }
                }
            }
        } else {
            // Remote – use URLSession with caching
            let request = URLRequest(url: file.url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 60)
            task = URLSession.shared.dataTask(with: request) { [weak imageView] data, response, error in
                guard let data = data else { return }

                // Progressive loading for remote files too
                if let source = CGImageSourceCreateWithData(data as CFData, nil) {
                    self.imageSource = source

                    // Initial size from metadata
                    if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                       let width = properties[kCGImagePropertyPixelWidth] as? Int,
                       let height = properties[kCGImagePropertyPixelHeight] as? Int {
                        let size = CGSize(width: width, height: height)
                        DispatchQueue.main.async { [weak self] in
                            imageView?.frame = CGRect(origin: .zero, size: size)
                            self?.container?.updateContentSize(to: size)
                        }
                    }

                    // Load with downsampling
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceShouldCacheImmediately: false,
                        kCGImageSourceThumbnailMaxPixelSize: 4096
                    ]

                    if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                        let uiImage = UIImage(cgImage: cgImage)
                        DispatchQueue.main.async { [weak self] in
                            imageView?.image = uiImage
                            self?.container?.updateContentSize(to: uiImage.size)
#if DEBUG
                            print("[ImageRenderer] Loaded remote image size: \(uiImage.size)")
#endif
                        }
                    }
                }
            }
            task?.resume()
        }
    }

    func cleanUp() {
        task?.cancel()
        imageView?.image = nil
        imageView?.removeFromSuperview()
        imageView = nil
        imageSource = nil
    }
}
