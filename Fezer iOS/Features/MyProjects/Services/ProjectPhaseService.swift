import Foundation
import Supabase

// MARK: - Project Phase Service
/// Provides CRUD operations for project phases stored in Supabase.
/// The service follows the same pattern used across other domain services
/// (e.g. `ProjectDrawingService`).
@MainActor
final class ProjectPhaseService: ObservableObject {
    static let shared = ProjectPhaseService()
    
    // Published list of phases for currently loaded project (optional convenience)
    @Published private(set) var phases: [ProjectPhase] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String? = nil
    
    // MARK: - Private
    private let supabase = SupabaseService.shared.supabaseClient
    // Fully-qualified table reference including schema to avoid 404 errors when the default search_path does not contain the custom schema.
    private let tableName = "project_phases"
    
    private init() {}
    
    // MARK: - Date helpers
    private static let postgresDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSZZZZZ"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
    private static let iso8601Millis: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZZZZZ"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
    private static let iso8601 = ISO8601DateFormatter()
    
    private static let customDateDecodingStrategy: JSONDecoder.DateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let dateString = try container.decode(String.self)
        if let date = postgresDateFormatter.date(from: dateString) {
            return date
        }
        if let date = iso8601Millis.date(from: dateString) {
            return date
        }
        if let date = iso8601.date(from: dateString) {
            return date
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognised date format \(dateString)")
    }
    
    // MARK: - Public CRUD
    /// Fetch all phases for a given project (ordered by creation date ascending).
    func fetchPhases(for projectId: UUID) async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        do {
            let response = try await supabase
                .from(tableName)
                .select()
                .eq("project_id", value: projectId.uuidString.lowercased())
                .order("created_at", ascending: true)
                .execute()
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
            if let raw = try? decoder.decode([ProjectPhaseResponse].self, from: response.data) {
                let isoFormatter = ISO8601DateFormatter()
                let loaded = raw.compactMap { record -> ProjectPhase? in
                    guard
                        let id = UUID(uuidString: record.id),
                        let projectUUID = UUID(uuidString: record.project_id),
                        let created = isoFormatter.date(from: record.created_at)
                    else { return nil }
                    let start = record.start_date.flatMap { isoFormatter.date(from: $0) }
                    let end = record.end_date.flatMap { isoFormatter.date(from: $0) }
                    let updated = record.updated_at.flatMap { isoFormatter.date(from: $0) }
                    return ProjectPhase(
                        id: id,
                        projectId: projectUUID,
                        name: record.name,
                        startDate: start,
                        endDate: end,
                        description: record.description,
                        createdAt: created,
                        updatedAt: updated
                    )
                }
                .sorted { $0.createdAt > $1.createdAt }
                await MainActor.run {
                    self.phases = loaded
                    self.isLoading = false
                }
            } else {
                throw NSError(domain: "ProjectPhaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to decode phase response"])
            }
        } catch {
            await MainActor.run {
                self.isLoading = false
                self.errorMessage = error.localizedDescription
            }
        }
    }
    
    /// Create a new phase in Supabase and update local state.
    func createPhase(_ phase: ProjectPhase) async throws {
        let iso = ISO8601DateFormatter()
        let insert = ProjectPhaseInsert(
            id: phase.id.uuidString,
            project_id: phase.projectId.uuidString,
            name: phase.name,
            start_date: phase.startDate.map { iso.string(from: $0) },
            end_date: phase.endDate.map { iso.string(from: $0) },
            description: phase.description,
            created_at: iso.string(from: phase.createdAt)
        )
        let response = try await supabase
            .from(tableName)
            .insert(insert)
            .select()
            .single()
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = Self.customDateDecodingStrategy
        let inserted = try decoder.decode(ProjectPhaseResponse.self, from: response.data)
        // Map to domain model and append
        let newPhase = ProjectPhase(
            id: UUID(uuidString: inserted.id) ?? phase.id,
            projectId: phase.projectId,
            name: inserted.name,
            startDate: inserted.start_date.flatMap { ISO8601DateFormatter().date(from: $0) },
            endDate: inserted.end_date.flatMap { ISO8601DateFormatter().date(from: $0) },
            description: inserted.description,
            createdAt: phase.createdAt,
            updatedAt: phase.updatedAt
        )
        await MainActor.run {
            phases.append(newPhase)
        }
    }
    
    /// Update existing phase in Supabase and local cache.
    func updatePhase(_ phase: ProjectPhase) async throws {
        let iso = ISO8601DateFormatter()
        let updateBody = ProjectPhaseUpdate(
            name: phase.name,
            start_date: phase.startDate.map { iso.string(from: $0) },
            end_date: phase.endDate.map { iso.string(from: $0) },
            description: phase.description
        )
        _ = try await supabase
            .from(tableName)
            .update(updateBody)
            .eq("id", value: phase.id.uuidString)
            .single()
            .execute()
        // Update local cache
        if let idx = phases.firstIndex(where: { $0.id == phase.id }) {
            await MainActor.run {
                phases[idx] = phase
            }
        }
    }
    
    /// Delete (hard) a phase.
    func deletePhase(_ phase: ProjectPhase) async throws {
        _ = try await supabase
            .from(tableName)
            .delete()
            .eq("id", value: phase.id.uuidString)
            .single()
            .execute()
        await MainActor.run {
            phases.removeAll { $0.id == phase.id }
        }
    }
} 