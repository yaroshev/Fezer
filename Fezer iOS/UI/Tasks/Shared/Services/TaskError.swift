import Foundation

enum TaskError: LocalizedError {
    case fetchFailed(String)
    case createFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case invalidData
    case unauthorized
    case inventoryAllocationConflict(String)
    case duplicateParticipationRequest

    var errorDescription: String? {
        switch self {
        case .fetchFailed(let message):
            return "Failed to fetch tasks: \(message)"
        case .createFailed(let message):
            return "Failed to create task: \(message)"
        case .updateFailed(let message):
            return "Failed to update task: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete task: \(message)"
        case .invalidData:
            return "Invalid task data received"
        case .unauthorized:
            return "You don't have permission to perform this action"
        case .inventoryAllocationConflict(let message):
            return message
        case .duplicateParticipationRequest:
            return "You already have a pending request for this task."
        }
    }
}
