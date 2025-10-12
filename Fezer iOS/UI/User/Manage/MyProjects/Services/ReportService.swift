import Foundation
import SwiftUI

/// Centralised helper for fetching, creating, and submitting project reports.
/// This implementation is intentionally minimal so we can flesh it out incrementally.
@MainActor
final class ReportService: ObservableObject {
    // MARK: - Published State
    @Published var drafts: [RemoteReportDraft] = []

    // MARK: - Lifecycle
    static let shared = ReportService()
    private init() {}

    // MARK: - API (placeholders)
    func fetchDrafts(for projectId: UUID) async throws {
        // TODO: Replace with real networking / database logic
        // For now we just simulate an empty fetch.
        await MainActor.run { drafts = [] }
    }

    func createDraft(name: String, description: String?, pages: [UUID]) async throws -> RemoteReportDraft {
        // TODO: Implement create logic
        let newDraft = RemoteReportDraft(id: UUID(), name: name, description: description, pages: pages, createdAt: Date())
        await MainActor.run { drafts.append(newDraft) }
        return newDraft
    }
}

// MARK: - Models (stubs)
struct RemoteReportDraft: Identifiable {
    let id: UUID
    var name: String
    var description: String?
    var pages: [UUID]
    var createdAt: Date
} 