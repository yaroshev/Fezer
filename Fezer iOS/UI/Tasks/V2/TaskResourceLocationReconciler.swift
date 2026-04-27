import Foundation

// MARK: - Task ↔ inventory location copy
/// Allocation (`allocated_to_task`) is planning only. Physical placement is `api.location` (last scan).

enum TaskResourceLocationReconciler {

    static func primaryLocationLine(last: Loc?) -> String {
        if let label = last?.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty {
            return "Last scan: \(label)"
        }
        if let lat = last?.lat, let lng = last?.lng {
            return String(format: "Last scan: %.5f, %.5f", lat, lng)
        }
        return "No scan yet"
    }

    /// One short line when it helps; hidden when it would add noise.
    static func compactHint(for task: TaskDetailed) -> String? {
        switch phase(for: task) {
        case .ended:
            return nil
        case .future:
            return "Planned for this task — expect last scan until it moves."
        case .inProgress:
            return "Task active — last scan is ground truth until updated."
        case .onHold:
            return "On hold — last scan is the best physical hint."
        }
    }

    private enum Phase {
        case future, inProgress, onHold, ended
    }

    private static func phase(for task: TaskDetailed) -> Phase {
        switch task.status {
        case .completed, .cancelled:
            return .ended
        case .onHold:
            return .onHold
        case .active, .pendingCompletionReview:
            return .inProgress
        case .upcoming:
            if let s = task.startDate, s <= Date() {
                return .inProgress
            }
            return .future
        }
    }
}
