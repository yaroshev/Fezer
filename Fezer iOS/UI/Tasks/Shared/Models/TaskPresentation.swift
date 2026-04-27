import SwiftUI

// MARK: - Now / Next (matches `TasksView` tab filtering)

enum TaskNowNextTab: String, CaseIterable {
    case now = "Now"
    case next = "Next"

    var icon: String {
        switch self {
        case .now: return "bolt.fill"
        case .next: return "arrow.right"
        }
    }
}

enum TaskNowNextFilter {
    /// “Now” = in progress or due now — not calendar-upcoming with a future start (those go to “Next”).
    static func nowTasks(_ tasks: [TaskDetailed]) -> [TaskDetailed] {
        let now = Date()
        return tasks.filter { task in
            switch task.status {
            case .completed, .cancelled:
                return false
            case .active, .onHold, .pendingCompletionReview:
                return true
            case .upcoming:
                if task.isOverdue { return true }
                guard let start = task.startDate else {
                    return true
                }
                return start <= now
            }
        }
    }

    /// “Next” = upcoming work scheduled for a future start (not unscheduled backlog).
    static func nextTasks(_ tasks: [TaskDetailed]) -> [TaskDetailed] {
        let now = Date()
        return tasks.filter { task in
            guard task.status == .upcoming else { return false }
            guard let start = task.startDate else { return false }
            return start > now
        }
    }
}

// MARK: - Spacetime Extensions

extension TaskDetailed {

    var spatialLabel: String? {
        if let path = locationPath, !path.isEmpty { return path }
        if let name = locationName, !name.isEmpty { return name }
        if let loc = location, !loc.isEmpty { return loc }
        if let projLoc = projectLocation, !projLoc.isEmpty { return projLoc }
        if let proj = projectName, !proj.isEmpty { return proj }
        return nil
    }

    var temporalLabel: String? {
        guard let due = dueDate else { return nil }
        if status == .completed { return nil }
        let now = Date()
        let delta = due.timeIntervalSince(now)

        if delta < 0 {
            let elapsed = -delta
            if elapsed < 3600 { return "\(Int(elapsed / 60))m overdue" }
            if elapsed < 86400 { return "\(Int(elapsed / 3600))h overdue" }
            return "\(Int(elapsed / 86400))d overdue"
        }

        if delta < 3600 { return "Due in \(max(1, Int(delta / 60)))m" }
        if delta < 86400 { return "Due in \(Int(delta / 3600))h" }

        let cal = Calendar.current
        if cal.isDateInTomorrow(due) {
            let f = DateFormatter(); f.dateFormat = "h:mm a"
            return "Due tomorrow, \(f.string(from: due))"
        }
        if cal.isDate(due, equalTo: now, toGranularity: .weekOfYear) {
            let f = DateFormatter(); f.dateFormat = "EEEE"
            return "Due \(f.string(from: due))"
        }
        let f = DateFormatter(); f.dateFormat = "MMM d"
        return "Due \(f.string(from: due))"
    }

    var temporalColor: Color {
        guard let due = dueDate, status != .completed else { return .secondary }
        let delta = due.timeIntervalSince(Date())
        if delta < 0 { return .red }
        if delta < 7200 { return .orange }
        return .secondary
    }

    var pathProgress: Double {
        guard let p = progress else { return 0 }
        return max(0, min(p / 100, 1))
    }

    var priorityDotColor: Color {
        switch priority {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }

    /// Task can be shared only when due date and location are set.
    var isShareable: Bool {
        dueDate != nil && locationId != nil
    }
} 