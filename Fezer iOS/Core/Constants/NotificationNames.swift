import Foundation

struct NotificationNames {
    static let requestProcessed = NSNotification.Name("requestProcessed")
    static let credentialDeleted = NSNotification.Name("credentialDeleted")
    static let blueprintViewportChanged = NSNotification.Name("blueprintViewportChanged")
    static let blueprintPageChanged = NSNotification.Name("blueprintPageChanged")
    /// Broadcast when a shape tool becomes active or cleared to toggle navigation lock.
    static let markupInteractionActive = NSNotification.Name("markupInteractionActive")
    static let shapeSelectionChanged = NSNotification.Name("shapeSelectionChanged")
    static let shapeStyleUpdated = NSNotification.Name("shapeStyleUpdated")
    static let openAnnotation = NSNotification.Name("openAnnotation")
    static let draftReloaded = NSNotification.Name("draftReloaded")
    static let shapeRemoved = NSNotification.Name("shapeRemoved")
    static let pinRemoved = NSNotification.Name("pinRemoved")
    static let startWelcomeTour = NSNotification.Name("startWelcomeTour")
    static let switchToHomeTab = NSNotification.Name("switchToHomeTab")
} 