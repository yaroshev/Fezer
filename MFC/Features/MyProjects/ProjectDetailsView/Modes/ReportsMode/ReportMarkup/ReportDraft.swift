import Foundation
import SwiftUI

/// Model representing a single report draft consisting of annotations across multiple pages.
/// Metadata (title/description) can be edited by the user when a draft is first created.
struct ReportDraft: Identifiable, Hashable {
    let id: UUID
    /// Identifier returned by the backend once the draft has been persisted –
    /// used to reconcile local edits with the remote copy. `nil` while the
    /// draft exists only locally.
    var remoteId: UUID? = nil
    var title: String
    var description: String
    var createdAt: Date
    /// Category of the report (progress / inspection / safety)
    var type: ReportType

    // Stored per-page annotation lists. Key = Blueprint (page) id.
    var pageAnnotations: [UUID: [ReportAnnotation]]

    init(title: String, description: String, type: ReportType = .progress, pages: Set<UUID> = []) {
        self.id = UUID()
        self.remoteId = nil
        self.title = title
        self.description = description
        self.createdAt = Date()
        self.type = type
        // Initialize empty annotation arrays for the provided pages so we can switch immediately.
        var dict: [UUID: [ReportAnnotation]] = [:]
        for id in pages { dict[id] = [] }
        self.pageAnnotations = dict
    }
} 