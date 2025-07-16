import UIKit
import ImageIO

/// Renders image files (JPEG, PNG, etc.) into the `ViewfinderView`.
final class ImageRenderer: BaseRenderer {
    
    // MARK: - Properties
    private var imageView: UIImageView?
    private var task: URLSessionDataTask?
    private var imageSource: CGImageSource?
    
    // MARK: - Configuration
    private struct Configuration {
        static let maxImageSize: CGFloat = 4096
        static let memoryMappedThreshold: Int64 = 10 * 1024 * 1024 // 10MB
        static let timeoutInterval: TimeInterval = 60
    }
    
    // MARK: - ViewfinderRenderer Implementation
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        
        guard file.type == .image else {
            updateState(.error("Invalid file type for image renderer"))
            completion(.error("Invalid file type for image renderer"))
            return
        }
        
        log("Starting image render for: \(file.fileName)")
        
        // Configure viewfinder for images
        view.fitMode = .coverHeight
        
        // Create and configure image view
        let imageView = UIImageView()
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = .systemBackground
        imageView.clipsToBounds = true
        
        view.displayContent(imageView)
        self.imageView = imageView
        
        // Load image based on source type
        if file.url.isFileURL {
            loadLocalImage(from: file.url, completion: completion)
        } else {
            loadRemoteImage(from: file.url, completion: completion)
        }
    }
    
    override func cleanUp() {
        log("Cleaning up image renderer")
        task?.cancel()
        task = nil
        
        imageView?.image = nil
        imageView?.removeFromSuperview()
        imageView = nil
        
        imageSource = nil
        
        super.cleanUp()
    }
    
    // MARK: - Image Loading
    private func loadLocalImage(from url: URL, completion: @escaping (RendererState) -> Void) {
        executeOnBackgroundQueue { [weak self] in
            guard let self = self else { return }
            
            do {
                // Get file size for optimization strategy
                let resourceValues = try url.resourceValues(forKeys: [.fileSizeKey])
                let fileSize = Int64(resourceValues.fileSize ?? 0)
                
                if fileSize < Configuration.memoryMappedThreshold {
                    // Use memory-mapped loading for smaller files
                    self.loadImageWithMemoryMapping(from: url, completion: completion)
                } else {
                    // Use progressive loading for larger files
                    self.loadImageWithProgressiveDecoding(from: url, completion: completion)
                }
            } catch {
                self.executeOnMainQueue {
                    self.updateState(.error("Failed to access file: \(error.localizedDescription)"))
                    completion(.error("Failed to access file: \(error.localizedDescription)"))
                }
            }
        }
    }
    
    private func loadRemoteImage(from url: URL, completion: @escaping (RendererState) -> Void) {
        let request = URLRequest(
            url: url,
            cachePolicy: .returnCacheDataElseLoad,
            timeoutInterval: Configuration.timeoutInterval
        )
        
        task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                self.executeOnMainQueue {
                    self.updateState(.error("Network error: \(error.localizedDescription)"))
                    completion(.error("Network error: \(error.localizedDescription)"))
                }
                return
            }
            
            guard let data = data else {
                self.executeOnMainQueue {
                    self.updateState(.error("No data received"))
                    completion(.error("No data received"))
                }
                return
            }
            
            self.loadImageFromData(data, completion: completion)
        }
        
        task?.resume()
    }
    
    private func loadImageWithMemoryMapping(from url: URL, completion: @escaping (RendererState) -> Void) {
        do {
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            loadImageFromData(data, completion: completion)
        } catch {
            executeOnMainQueue {
                updateState(.error("Failed to load image: \(error.localizedDescription)"))
                completion(.error("Failed to load image: \(error.localizedDescription)"))
            }
        }
    }
    
    private func loadImageWithProgressiveDecoding(from url: URL, completion: @escaping (RendererState) -> Void) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            executeOnMainQueue {
                updateState(.error("Failed to create image source"))
                completion(.error("Failed to create image source"))
            }
            return
        }
        
        imageSource = source
        
        // Get dimensions upfront for better layout
        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = properties[kCGImagePropertyPixelWidth] as? Int,
           let height = properties[kCGImagePropertyPixelHeight] as? Int {
            
            let size = CGSize(width: width, height: height)
            executeOnMainQueue { [weak self] in
                self?.imageView?.frame = CGRect(origin: .zero, size: size)
                self?.container?.updateContentSize(to: size)
            }
        }
        
        // Load with downsampling
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: Configuration.maxImageSize
        ]
        
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            let uiImage = UIImage(cgImage: cgImage)
            executeOnMainQueue { [weak self] in
                self?.imageView?.image = uiImage
                self?.container?.updateContentSize(to: uiImage.size)
                self?.updateState(.loaded)
                self?.log("Loaded local image: \(uiImage.size)")
                completion(.loaded)
            }
        } else {
            executeOnMainQueue {
                updateState(.error("Failed to decode image"))
                completion(.error("Failed to decode image"))
            }
        }
    }
    
    private func loadImageFromData(_ data: Data, completion: @escaping (RendererState) -> Void) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            executeOnMainQueue {
                updateState(.error("Failed to create image source from data"))
                completion(.error("Failed to create image source from data"))
            }
            return
        }
        
        imageSource = source
        
        // Get dimensions upfront for better layout
        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = properties[kCGImagePropertyPixelWidth] as? Int,
           let height = properties[kCGImagePropertyPixelHeight] as? Int {
            
            let size = CGSize(width: width, height: height)
            executeOnMainQueue { [weak self] in
                self?.imageView?.frame = CGRect(origin: .zero, size: size)
                self?.container?.updateContentSize(to: size)
            }
        }
        
        // Load with downsampling
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: Configuration.maxImageSize
        ]
        
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            let uiImage = UIImage(cgImage: cgImage)
            executeOnMainQueue { [weak self] in
                self?.imageView?.image = uiImage
                self?.container?.updateContentSize(to: uiImage.size)
                self?.updateState(.loaded)
                self?.log("Loaded image: \(uiImage.size)")
                completion(.loaded)
            }
        } else {
            executeOnMainQueue {
                updateState(.error("Failed to decode image data"))
                completion(.error("Failed to decode image data"))
            }
        }
    }
}
