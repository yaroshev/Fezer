import Foundation

// MARK: - ProjectPhase Model
/// Represents a single phase of a construction project (e.g. "Foundations", "Framing", "Finishing").
/// A phase acts as a logical folder for drawings, documents and tasks.
/// - Note: Primary storage is v2 `api.object` with `type = project_phase`. Legacy `project_phases` rows
///   are still merged into reads until fully migrated.
struct ProjectPhase: Identifiable, Codable, Hashable {
    let id: UUID
    let projectId: UUID
    var name: String
    var startDate: Date?
    var endDate: Date?
    var description: String?
    let createdAt: Date
    var updatedAt: Date?

    init(id: UUID = UUID(),
         projectId: UUID,
         name: String,
         startDate: Date? = nil,
         endDate: Date? = nil,
         description: String? = nil,
         createdAt: Date = Date(),
         updatedAt: Date? = nil) {
        self.id = id
        self.projectId = projectId
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.description = description
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Database Response Models
/// Raw response for a phase coming from Supabase (dates as `String`s).
struct ProjectPhaseResponse: Codable {
    let id: String
    let project_id: String
    let name: String
    let start_date: String?
    let end_date: String?
    let description: String?
    let created_at: String
    let updated_at: String?
}

// MARK: - Insert / Update DTOs
struct ProjectPhaseInsert: Codable {
    let id: String
    let project_id: String
    let name: String
    let start_date: String?
    let end_date: String?
    let description: String?
    let created_at: String
}

struct ProjectPhaseUpdate: Codable {
    let name: String?
    let start_date: String?
    let end_date: String?
    let description: String?
}

// MARK: - V2 (`api.object`, type `project_phase`)

extension ProjectPhase {
    init?(obj: Obj) {
        guard obj.isProjectPhase, let pid = obj.projectId else { return nil }
        id = obj.id
        projectId = pid
        name = obj.name
        startDate = obj.startDate
        endDate = obj.phaseEndDate
        description = obj.taskDescription
        createdAt = obj.createdAt
        updatedAt = obj.updatedAt
    }

}
