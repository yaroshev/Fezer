import Foundation

/// Write/mutation operations for Project Details (creating tasks, annotations, etc.)
@MainActor
protocol ProjectDetailsPortOUT {
    // Blueprint
    func addBlueprint(to projectId: UUID, name: String, description: String?, fileData: Data, fileName: String, fileType: String, phaseId: UUID?) async throws -> Blueprint

    // Task Pins
    func createTaskPin(_ pin: TaskPin) async throws
    func updateTaskPin(_ pin: TaskPin) async throws
    func deleteTaskPin(taskId: UUID) async throws

    // Alignment Pins
    func saveAlignmentPins(_ pins: [AlignmentPin], layerId: UUID) async throws
}

/// Placeholder Supabase-backed implementation (functions to be filled incrementally).
@MainActor
final class SupabaseProjectDetailsPortOUT: ProjectDetailsPortOUT {
    static let shared = SupabaseProjectDetailsPortOUT()

    private let blueprintService = BlueprintService()
    private let taskService = ProjectTaskService.shared
    private let alignmentPinManager = AlignmentPinManager.shared

    private init() {}

    func addBlueprint(to projectId: UUID, name: String, description: String?, fileData: Data, fileName: String, fileType: String, phaseId: UUID?) async throws -> Blueprint {
        return try await blueprintService.addBlueprint(to: projectId, name: name, description: description, fileData: fileData, fileName: fileName, fileType: fileType, phaseId: phaseId)
    }

    func createTaskPin(_ pin: TaskPin) async throws {
        _ = try await taskService.createTask(pin.task)
    }

    func updateTaskPin(_ pin: TaskPin) async throws {
        _ = try await taskService.updateTask(pin.task)
    }

    func deleteTaskPin(taskId: UUID) async throws {
        try await taskService.deleteTask(id: taskId)
    }

    func saveAlignmentPins(_ pins: [AlignmentPin], layerId: UUID) async throws {
        throw UnimplementedError()
    }
}

// Simple placeholder error used until implementation is added.
struct UnimplementedError: Error {} 