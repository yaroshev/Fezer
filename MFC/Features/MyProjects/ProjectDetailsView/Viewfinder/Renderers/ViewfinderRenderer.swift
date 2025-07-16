import UIKit

/// Represents the current state of a renderer
public enum RendererState {
    case idle
    case loading
    case loaded
    case error(String)
}

/// A common interface for all renderers that display content inside a `ViewfinderView`.
public protocol ViewfinderRenderer: AnyObject {
    /// The current state of the renderer
    var state: RendererState { get }
    
    /// The container view that hosts this renderer
    var container: ScrollableViewfinder? { get set }
    
    /// Render the supplied `ProjectFile` inside the provided view.
    /// - Parameters:
    ///   - view: The view that will host the rendered content.
    ///   - file: The file to render.
    ///   - completion: Called when rendering is complete (success or failure)
    func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void)
    
    /// Release heavy resources when no longer needed.
    func cleanUp()
    
    /// Reset the renderer to its initial state
    func reset()
    
    /// Update the renderer's configuration (called when container changes)
    func updateConfiguration()
}

// MARK: - Default Implementations
public extension ViewfinderRenderer {
    func reset() {
        cleanUp()
    }
    
    func updateConfiguration() {
        // Default implementation does nothing
    }
}

// MARK: - Renderer Factory
public enum RendererFactory {
    /// Creates the appropriate renderer for the given file type
    /// - Parameter file: The file to render
    /// - Returns: A configured renderer instance
    public static func createRenderer(for file: ProjectFile) -> ViewfinderRenderer {
        switch file.type {
        case .image:
            return ImageRenderer()
        case .document:
            return DocumentRenderer()
        case .model3D:
            return Model3DRenderer()
        case .unknown:
            // Fallback: inspect URL string for common patterns
            let lower = file.url.lastPathComponent.lowercased()
            if lower.hasSuffix(".pdf") {
                return DocumentRenderer()
            } else if [".png", ".jpg", ".jpeg", ".heic", ".tiff", ".bmp", ".gif"].contains(where: { lower.hasSuffix($0) }) {
                return ImageRenderer()
            } else {
                // Use FallbackRenderer for truly unknown file types
                return FallbackRenderer()
            }
        }
    }
} 