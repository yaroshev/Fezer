import Foundation
import Combine

/// Read-only queries for Project Details (blueprints, phases, pins, etc.)
@MainActor
protocol ProjectDetailsPortIN {
    func fetchBlueprints(projectId: UUID, phaseId: UUID?, showUnassigned: Bool) async throws -> [Blueprint]
    func fetchPhases(projectId: UUID) async throws -> [ProjectPhase]
    func fetchTaskPins(projectId: UUID, layerId: UUID?) async throws -> [TaskPin]
    func fetchAlignmentPins(layerId: UUID) async throws -> [AlignmentPin]
}

/// Concrete Supabase-backed implementation bridging to existing services.
@MainActor
final class SupabaseProjectDetailsPortIN: ProjectDetailsPortIN {
    static let shared = SupabaseProjectDetailsPortIN()

    private let blueprintService = BlueprintService()
    private let phaseService = ProjectPhaseService.shared
    private let taskPinManager = TaskPinManager.shared
    private let alignmentPinManager = AlignmentPinManager.shared

    private init() {}

    // MARK: - Blueprints / Layers
    func fetchBlueprints(projectId: UUID, phaseId: UUID?, showUnassigned: Bool = false) async throws -> [Blueprint] {
        await blueprintService.loadBlueprints(for: projectId, phaseId: phaseId, showUnassigned: showUnassigned)
        return blueprintService.availableBlueprints
    }

    // MARK: - Phases
    func fetchPhases(projectId: UUID) async throws -> [ProjectPhase] {
        await phaseService.fetchPhases(for: projectId)
        return phaseService.phases
    }

    // MARK: - Task Pins
    func fetchTaskPins(projectId: UUID, layerId: UUID? = nil) async throws -> [TaskPin] {
        await taskPinManager.loadTaskPins(for: projectId, layerId: layerId)
        return taskPinManager.taskPins
    }

    // MARK: - Alignment Pins
    func fetchAlignmentPins(layerId: UUID) async throws -> [AlignmentPin] {
        await alignmentPinManager.switchToLayer(layerId)
        return alignmentPinManager.alignmentPins
    }
} 