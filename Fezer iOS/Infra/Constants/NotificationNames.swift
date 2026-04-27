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
    static let switchToHomeTab = NSNotification.Name("switchToHomeTab")
    /// `userInfo["noteId"]` = `UUID` — Tabbed home syncs the scratchpad, selects the page, and raises clipboard.
    static let openSharedNote = NSNotification.Name("openSharedNote")
    static let switchToAITab = NSNotification.Name("switchToAITab")
    static let toolsInventoryChanged = NSNotification.Name("toolsInventoryChanged")
    static let suppliesInventoryChanged = NSNotification.Name("suppliesInventoryChanged")
    static let teamDidUpdate = NSNotification.Name("teamDidUpdate")
    /// `api.object` task row changed (insert/update/delete) — refresh task lists.
    static let tasksRealtimeChanged = NSNotification.Name("tasksRealtimeChanged")
    /// `api.object` note row changed (insert/update/delete/archive) — refresh scratchpad notes.
    static let notesRealtimeChanged = NSNotification.Name("notesRealtimeChanged")
    /// Gemini API key saved or cleared in Keychain (Developer → Environment).
    static let aiGeminiConfigChanged = NSNotification.Name("aiGeminiConfigChanged")
    /// New row in `api.notifications` for the signed-in user (Realtime).
    static let notificationsFeedChanged = NSNotification.Name("notificationsFeedChanged")
    /// `api.notifications(type = note_shared)` arrived for this user; refresh note grants.
    static let noteShareAccessChanged = NSNotification.Name("noteShareAccessChanged")
    /// User tapped a remote notification; `userInfo` is the APNs payload (custom data under your server’s keys).
    static let remoteNotificationOpened = NSNotification.Name("remoteNotificationOpened")
}
