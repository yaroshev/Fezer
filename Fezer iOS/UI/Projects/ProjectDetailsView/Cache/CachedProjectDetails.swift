import Foundation

/// Snapshot of data needed for Project Details that we persist on disk.
struct CachedProjectDetails: Codable {
    let projectId: UUID
    let phases: [ProjectPhase]
    let blueprints: [Blueprint]
    let lastModified: Date

    /// Computes the most recent modification date from supplied entities.
    static func computeLastModified(phases: [ProjectPhase], blueprints: [Blueprint]) -> Date {
        let phaseDates = phases.map { $0.updatedAt ?? $0.createdAt }
        let bpDates = blueprints.map { $0.updatedAt ?? $0.createdAt }
        return (phaseDates + bpDates).max() ?? .distantPast
    }
} 