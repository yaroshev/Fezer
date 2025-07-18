import Foundation

/// OUT port responsible for persisting report–related data to the backend (Supabase).
/// All write-operations from the Report Create/Markup workflow **must** flow through
/// this abstraction to guarantee a single source of truth and avoid local/remote
/// state mismatches.
@MainActor
protocol ReportPortOUT {
    /// Persists a newly created draft for the given project and returns the draft
    /// updated with any server-side generated identifiers.
    func createDraft(_ draft: ReportDraft, projectId: UUID) async throws -> ReportDraft

    /// Persists updates to an existing draft.
    func updateDraft(_ draft: ReportDraft) async throws

    /// Deletes a draft (local cache should remove it upon successful completion).
    func deleteDraft(id: UUID) async throws

    /// Converts the provided draft into a final **ProgressReport**, stores it on
    /// the backend, and returns the canonical report model produced by the server.
    func submitDraft(_ draft: ReportDraft, projectId: UUID) async throws -> ProgressReport
}

// MARK: – Default Supabase-backed implementation
@MainActor
final class SupabaseReportPortOUT: ReportPortOUT, ObservableObject {
    static let shared = SupabaseReportPortOUT()
    private init() {}

    // TODO: Inject concrete Supabase client once available
    // private let client = SupabaseClient.shared

    func createDraft(_ draft: ReportDraft, projectId: UUID) async throws -> ReportDraft {
        // 1. Build payload (basic example, adjust to real schema later)
        let payload: [String: Any] = [
            "id": draft.id.uuidString,
            "project_id": projectId.uuidString,
            "title": draft.title,
            "description": draft.description,
            "type": draft.type.rawValue,
            "created_at": ISO8601DateFormatter().string(from: draft.createdAt),
            // Serialise annotations per page – this is placeholder JSON.
            "page_annotations": try encodePageAnnotations(draft.pageAnnotations)
        ]

        #if DEBUG
        print("[ReportPortOUT] Creating draft with payload → \(payload)")
        #endif

        // 2. Call remote procedure / table insert (stub)
        // try await client.insert(into: "report_drafts", payload: payload)

        // 3. Return draft (in real world, return server-side identifiers)
        return draft
    }

    func updateDraft(_ draft: ReportDraft) async throws {
        // TODO: Implement update call – for now just log.
        #if DEBUG
        print("[ReportPortOUT] Updating draft \(draft.id)")
        #endif
    }

    func deleteDraft(id: UUID) async throws {
        // TODO: Implement delete call – for now just log.
        #if DEBUG
        print("[ReportPortOUT] Deleting draft \(id)")
        #endif
    }

    func submitDraft(_ draft: ReportDraft, projectId: UUID) async throws -> ProgressReport {
        // TODO: Replace mock implementation with real Supabase call.
        #if DEBUG
        print("[ReportPortOUT] Submitting draft \(draft.id) for project \(projectId)")
        #endif
        // 1. Persist if needed
        try await updateDraft(draft)
        // 2. Create ProgressReport placeholder
        return ProgressReport(id: UUID(), projectId: projectId, createdAt: Date())
    }

    // Helper to JSON-encode page-annotation map
    private func encodePageAnnotations(_ map: [UUID: [ReportAnnotation]]) throws -> String {
        // Placeholder implementation that serialises only annotation identifiers per page.
        // Replace with full annotation serialisation once backend schema is finalised.
        let encodable: [String: [String]] = map.reduce(into: [:]) { result, element in
            let (pageId, annotations) = element
            result[pageId.uuidString] = annotations.map { $0.id.uuidString }
        }
        let data = try JSONSerialization.data(withJSONObject: encodable, options: [])
        guard let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }
}

// MARK: – Placeholder ProgressReport model (replace with real backend generated entity)
struct ProgressReport: Identifiable {
    let id: UUID
    let projectId: UUID
    let createdAt: Date
} 