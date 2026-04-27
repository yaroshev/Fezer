import Foundation
import UIKit
import ImageIO
import UniformTypeIdentifiers

@MainActor
class ImageOptimizationService {
    static let shared = ImageOptimizationService()
    
    private let maxImageDimension: CGFloat = 2048
    private let thumbnailSize: CGFloat = 300
    private let jpegQuality: CGFloat = 0.8
    
    // Cache for optimized images
    private var imageCache = NSCache<NSString, UIImage>()
    private var thumbnailCache = NSCache<NSString, UIImage>()
    
    private init() {
        configureCache()
    }
    
    private func configureCache() {
        // Configure main image cache
        imageCache.countLimit = 10 // Limit to 10 optimized images
        imageCache.totalCostLimit = 200 * 1024 * 1024 // 200MB limit
        
        // Configure thumbnail cache
        thumbnailCache.countLimit = 50 // More thumbnails allowed
        thumbnailCache.totalCostLimit = 50 * 1024 * 1024 // 50MB limit
        
        // Listen for memory warnings
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleMemoryWarning()
            }
        }
    }
    
    private func handleMemoryWarning() {
        print("🧹 ImageOptimizationService: Clearing caches due to memory warning")
        imageCache.removeAllObjects()
        thumbnailCache.removeAllObjects()
    }
    
    // MARK: - Public Methods
    
    /// Optimize large images (especially DNG files) for display
    func optimizeImage(_ image: UIImage, identifier: String) async -> UIImage? {
        let cacheKeyStr = "optimized_\(identifier)"
        
        // Check cache first
        if let cachedImage = imageCache.object(forKey: cacheKeyStr as NSString) {
            return cachedImage
        }
        
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self = self else {
                    continuation.resume(returning: nil)
                    return
                }
                
                let optimizedImage = self.performImageOptimization(image)
                
                DispatchQueue.main.async {
                    if let optimized = optimizedImage {
                        // Cache with cost based on estimated memory usage
                        let cost = Int(optimized.size.width * optimized.size.height * 4) // RGBA bytes
                        self.imageCache.setObject(optimized, forKey: cacheKeyStr as NSString, cost: cost)
                    }
                    continuation.resume(returning: optimizedImage)
                }
            }
        }
    }
    
    /// Generate thumbnail for quick preview
    func generateThumbnail(_ image: UIImage, identifier: String) async -> UIImage? {
        let cacheKeyStr = "thumb_\(identifier)"
        
        // Check cache first
        if let cachedThumbnail = thumbnailCache.object(forKey: cacheKeyStr as NSString) {
            return cachedThumbnail
        }
        
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async { [weak self] in
                guard let self = self else {
                    continuation.resume(returning: nil)
                    return
                }
                
                let thumbnail = self.performThumbnailGeneration(image)
                
                DispatchQueue.main.async {
                    if let thumb = thumbnail {
                        let cost = Int(thumb.size.width * thumb.size.height * 4)
                        self.thumbnailCache.setObject(thumb, forKey: cacheKeyStr as NSString, cost: cost)
                    }
                    continuation.resume(returning: thumbnail)
                }
            }
        }
    }
    
    /// Process image data efficiently (especially for DNG files)
    func processImageData(_ data: Data, identifier: String) async -> (optimized: UIImage?, thumbnail: UIImage?) {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self = self else {
                    continuation.resume(returning: (nil, nil))
                    return
                }
                
                // Use ImageIO for memory-efficient loading
                guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else {
                    continuation.resume(returning: (nil, nil))
                    return
                }
                
                // Get image properties without loading full image
                guard let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] else {
                    continuation.resume(returning: (nil, nil))
                    return
                }
                
                let pixelWidth = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                let pixelHeight = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                
                print("📸 Processing image: \(pixelWidth)x\(pixelHeight)")
                
                // Create thumbnail options for memory efficiency
                let thumbnailOptions: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: self.thumbnailSize
                ]
                
                // Create optimized options
                let optimizedOptions: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: self.maxImageDimension
                ]
                
                // Generate thumbnail
                var thumbnail: UIImage?
                if let thumbCGImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, thumbnailOptions as CFDictionary) {
                    thumbnail = UIImage(cgImage: thumbCGImage)
                }
                
                // Generate optimized image
                var optimized: UIImage?
                if let optimizedCGImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, optimizedOptions as CFDictionary) {
                    optimized = UIImage(cgImage: optimizedCGImage)
                }
                
                DispatchQueue.main.async {
                    // Cache results
                    if let thumb = thumbnail {
                        let thumbKey = NSString(string: "thumb_\(identifier)")
                        let thumbCost = Int(thumb.size.width * thumb.size.height * 4)
                        self.thumbnailCache.setObject(thumb, forKey: thumbKey, cost: thumbCost)
                    }
                    
                    if let opt = optimized {
                        let optKey = NSString(string: "optimized_\(identifier)")
                        let optCost = Int(opt.size.width * opt.size.height * 4)
                        self.imageCache.setObject(opt, forKey: optKey, cost: optCost)
                    }
                    
                    continuation.resume(returning: (optimized, thumbnail))
                }
            }
        }
    }
    
    // MARK: - Private Methods
    
    nonisolated private func performImageOptimization(_ image: UIImage) -> UIImage? {
        let size = image.size
        
        // Skip optimization if image is already small enough
        if max(size.width, size.height) <= maxImageDimension {
            return image
        }
        
        // Calculate new size maintaining aspect ratio
        let aspectRatio = size.width / size.height
        let newSize: CGSize
        
        if size.width > size.height {
            newSize = CGSize(width: maxImageDimension, height: maxImageDimension / aspectRatio)
        } else {
            newSize = CGSize(width: maxImageDimension * aspectRatio, height: maxImageDimension)
        }
        
        // Create graphics context with optimal settings
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        
        guard let context = UIGraphicsGetCurrentContext() else { return nil }
        
        // Optimize for quality with safe context operations
        context.interpolationQuality = .high
        context.setShouldAntialias(true)
        context.setAllowsAntialiasing(true)
        
        // Set safe stroke and fill colors to prevent CoreGraphics errors
        context.setStrokeColor(UIColor.clear.cgColor)
        context.setFillColor(UIColor.clear.cgColor)
        
        // Draw resized image
        image.draw(in: CGRect(origin: .zero, size: newSize))
        
        return UIGraphicsGetImageFromCurrentImageContext()
    }
    
    nonisolated private func performThumbnailGeneration(_ image: UIImage) -> UIImage? {
        let size = image.size
        let aspectRatio = size.width / size.height
        
        let thumbnailRect: CGRect
        if aspectRatio > 1 {
            // Landscape
            thumbnailRect = CGRect(x: 0, y: 0, width: thumbnailSize, height: thumbnailSize / aspectRatio)
        } else {
            // Portrait or square
            thumbnailRect = CGRect(x: 0, y: 0, width: thumbnailSize * aspectRatio, height: thumbnailSize)
        }
        
        UIGraphicsBeginImageContextWithOptions(thumbnailRect.size, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        
        image.draw(in: thumbnailRect)
        return UIGraphicsGetImageFromCurrentImageContext()
    }
    
    // MARK: - Cache Management
    
    func clearCache() {
        imageCache.removeAllObjects()
        thumbnailCache.removeAllObjects()
    }
    
    func getCacheStatus() -> (imageCount: Int, thumbnailCount: Int) {
        return (imageCache.totalCostLimit, thumbnailCache.totalCostLimit)
    }
} 
