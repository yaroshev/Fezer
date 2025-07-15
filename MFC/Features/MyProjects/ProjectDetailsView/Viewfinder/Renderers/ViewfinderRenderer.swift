import UIKit

/// A common interface for all renderers that display content inside a `ViewfinderView`.
public protocol ViewfinderRenderer: AnyObject {
    /// Render the supplied `ProjectFile` inside the provided view.
    /// - Parameters:
    ///   - view: The view that will host the rendered content.
    ///   - file: The file to render.
    func render(in view: ScrollableViewfinder, with file: ProjectFile)
    /// Release heavy resources when no longer needed.
    func cleanUp()
} 