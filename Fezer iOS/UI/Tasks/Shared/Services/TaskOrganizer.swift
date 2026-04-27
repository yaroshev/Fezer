import Foundation
import SwiftUI

// MARK: - Task Organizer (pure logic — no network, no state)

final class TaskOrganizer {
    static let shared = TaskOrganizer()
    private init() {}

    // MARK: - Sort

    func taskSort(_ a: TaskDetailed, _ b: TaskDetailed) -> Bool {
        if a.isDefaultDraftTask != b.isDefaultDraftTask {
            return a.isDefaultDraftTask
        }
        if a.isDefaultDraftTask && b.isDefaultDraftTask {
            if a.createdAt != b.createdAt { return a.createdAt > b.createdAt }
        }
        if a.priority.sortOrder != b.priority.sortOrder {
            return a.priority.sortOrder > b.priority.sortOrder
        }
        if a.isOverdue && !b.isOverdue { return true }
        if !a.isOverdue && b.isOverdue { return false }
        let aDue = a.dueDate ?? Date.distantFuture
        let bDue = b.dueDate ?? Date.distantFuture
        if aDue != bDue { return aDue < bDue }
        let titleOrder = a.title.localizedCaseInsensitiveCompare(b.title)
        if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
        return a.id.uuidString < b.id.uuidString
    }

    // MARK: - Organize (dispatch)

    func organize(_ tasks: [TaskDetailed], by mode: TaskOrganizationMode, currentUserId: UUID? = nil, participantCounts: [UUID: Int] = [:]) -> [TaskGroup] {
        switch mode {
        case .ownership: return organizeByOwnership(tasks, currentUserId: currentUserId, participantCounts: participantCounts)
        case .priority: return organizeByPriority(tasks)
        case .project: return organizeByProject(tasks)
        case .category: return organizeByCategory(tasks)
        case .assignee: return organizeByAssignee(tasks)
        case .team: return organizeByTeam(tasks)
        case .status: return organizeByStatus(tasks)
        case .dueDate: return organizeByDueDate(tasks)
        case .location: return organizeByLocation(tasks)
        }
    }

    // MARK: - By Ownership

    func organizeByOwnership(_ tasks: [TaskDetailed], currentUserId: UUID?, participantCounts: [UUID: Int] = [:]) -> [TaskGroup] {
        guard let uid = currentUserId else {
            return [TaskGroup(key: "all", displayName: "All Tasks", icon: "list.bullet", tint: .accentColor, tasks: tasks.sorted(by: taskSort))]
        }

        var myPrivate: [TaskDetailed] = []
        var myShared: [TaskDetailed] = []
        var sharedWithMe: [TaskDetailed] = []

        for task in tasks {
            if task.createdBy != uid {
                sharedWithMe.append(task)
            } else if isTaskShared(task, uid: uid, participantCounts: participantCounts) {
                myShared.append(task)
            } else {
                myPrivate.append(task)
            }
        }

        var groups: [TaskGroup] = []

        if !myPrivate.isEmpty {
            groups.append(TaskGroup(
                key: "my_tasks",
                displayName: "My Tasks",
                icon: "person.fill",
                tint: .green,
                tasks: myPrivate.sorted(by: taskSort)
            ))
        }

        if !myShared.isEmpty {
            groups.append(TaskGroup(
                key: "my_shared",
                displayName: "My Tasks · Shared",
                icon: "person.2.fill",
                tint: .blue,
                tasks: myShared.sorted(by: taskSort)
            ))
        }

        if !sharedWithMe.isEmpty {
            groups.append(TaskGroup(
                key: "shared_with_me",
                displayName: "Shared with Me",
                icon: "arrow.down.left.circle",
                tint: .purple,
                tasks: sharedWithMe.sorted(by: taskSort)
            ))
        }

        return groups
    }

    private func isTaskShared(_ task: TaskDetailed, uid: UUID, participantCounts: [UUID: Int]) -> Bool {
        if let count = participantCounts[task.id], count > 1 { return true }
        if let assigned = task.assignedTo, assigned != uid { return true }
        return false
    }

    // MARK: - By Priority

    func organizeByPriority(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        let order: [FezerTaskPriority] = [.extreme, .urgent, .high, .medium, .low]
        return order.compactMap { priority in
            let group = tasks.filter { $0.priority == priority }.sorted(by: taskSort)
            guard !group.isEmpty else { return nil }
            return TaskGroup(
                key: priority.rawValue,
                displayName: priority.displayName,
                icon: priorityIcon(priority),
                tint: priorityColor(priority),
                tasks: group
            )
        }
    }

    // MARK: - By Project

    func organizeByProject(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        Dictionary(grouping: tasks) { $0.projectName ?? "No Project" }
            .map { name, items in
                TaskGroup(
                    key: name,
                    displayName: name,
                    icon: name == "No Project" ? "tray" : "building.2",
                    tint: name == "No Project" ? .secondary : .blue,
                    tasks: items.sorted(by: taskSort)
                )
            }
            .sorted { a, b in
                if a.displayName == "No Project" { return false }
                if b.displayName == "No Project" { return true }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
    }

    // MARK: - By Category

    func organizeByCategory(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        Dictionary(grouping: tasks) { $0.categoryName ?? "Uncategorized" }
            .map { name, items in
                let icon = items.first?.categoryIcon ?? "folder"
                let colorStr = items.first?.categoryColor
                return TaskGroup(
                    key: name,
                    displayName: name,
                    icon: icon,
                    tint: colorStr.flatMap { colorFromName($0) } ?? .secondary,
                    tasks: items.sorted(by: taskSort)
                )
            }
            .sorted { a, b in
                if a.displayName == "Uncategorized" { return false }
                if b.displayName == "Uncategorized" { return true }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
    }

    // MARK: - By Assignee

    func organizeByAssignee(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        Dictionary(grouping: tasks) { $0.assignedFullName ?? "Unassigned" }
            .map { name, items in
                TaskGroup(
                    key: name,
                    displayName: name,
                    icon: name == "Unassigned" ? "person.badge.minus" : "person.fill",
                    tint: name == "Unassigned" ? .secondary : .accentColor,
                    tasks: items.sorted(by: taskSort)
                )
            }
            .sorted { a, b in
                if a.displayName == "Unassigned" { return false }
                if b.displayName == "Unassigned" { return true }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
    }

    // MARK: - By Team

    func organizeByTeam(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        // Team assignments are stored separately; for now group by project as proxy.
        // When team names are joined into TaskDetailed, this can be swapped to real team grouping.
        organizeByProject(tasks)
    }

    // MARK: - By Status

    func organizeByStatus(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        let order: [FezerTaskStatus] = [.active, .upcoming, .onHold, .completed, .cancelled]
        return order.compactMap { status in
            let group = tasks.filter { $0.status == status }.sorted(by: taskSort)
            guard !group.isEmpty else { return nil }
            return TaskGroup(
                key: status.rawValue,
                displayName: status.displayName,
                icon: status.icon,
                tint: statusColor(status),
                tasks: group
            )
        }
    }

    // MARK: - By Due Date

    func organizeByDueDate(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        let calendar = Calendar.current
        let now = Date()
        let todayEnd = calendar.endOfDay(for: now)
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: todayEnd) ?? todayEnd

        var overdue: [TaskDetailed] = []
        var today: [TaskDetailed] = []
        var thisWeek: [TaskDetailed] = []
        var later: [TaskDetailed] = []
        var noDate: [TaskDetailed] = []

        for task in tasks {
            guard let due = task.dueDate else { noDate.append(task); continue }
            if due < now && task.status != .completed { overdue.append(task) }
            else if due <= todayEnd { today.append(task) }
            else if due <= weekEnd { thisWeek.append(task) }
            else { later.append(task) }
        }

        var groups: [TaskGroup] = []
        if !overdue.isEmpty {
            groups.append(TaskGroup(key: "overdue", displayName: "Overdue", icon: "exclamationmark.triangle.fill", tint: .red, tasks: overdue.sorted(by: taskSort)))
        }
        if !today.isEmpty {
            groups.append(TaskGroup(key: "today", displayName: "Today", icon: "sun.max.fill", tint: .orange, tasks: today.sorted(by: taskSort)))
        }
        if !thisWeek.isEmpty {
            groups.append(TaskGroup(key: "this_week", displayName: "This Week", icon: "calendar", tint: .blue, tasks: thisWeek.sorted(by: taskSort)))
        }
        if !later.isEmpty {
            groups.append(TaskGroup(key: "later", displayName: "Later", icon: "calendar.badge.clock", tint: .secondary, tasks: later.sorted(by: taskSort)))
        }
        if !noDate.isEmpty {
            groups.append(TaskGroup(key: "no_date", displayName: "No Due Date", icon: "calendar.badge.minus", tint: .secondary, tasks: noDate.sorted(by: taskSort)))
        }
        return groups
    }

    // MARK: - By Location

    func organizeByLocation(_ tasks: [TaskDetailed]) -> [TaskGroup] {
        Dictionary(grouping: tasks) { task -> String in
            task.spatialLabel ?? "No Location"
        }
        .map { loc, items in
            let hasStructuredLocation = items.first?.locationId != nil
            return TaskGroup(
                key: loc,
                displayName: loc,
                icon: loc == "No Location" ? "mappin.slash" : (hasStructuredLocation ? "mappin.circle.fill" : "mappin.and.ellipse"),
                tint: loc == "No Location" ? .secondary : .green,
                tasks: items.sorted(by: taskSort)
            )
        }
        .sorted { a, b in
            if a.displayName == "No Location" { return false }
            if b.displayName == "No Location" { return true }
            return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
        }
    }

    // MARK: - Filter

    func filter(_ tasks: [TaskDetailed], with state: TaskFilterState, currentUserId: UUID?) -> [TaskDetailed] {
        let searchTerm = state.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return tasks.filter { task in
            // Status filter
            if !state.selectedStatuses.isEmpty && !state.selectedStatuses.contains(task.status) { return false }

            // Priority filter
            if !state.selectedPriorities.isEmpty && !state.selectedPriorities.contains(task.priority) { return false }

            // Project filter
            if let pid = state.projectId, task.projectId != pid { return false }

            // Category filter
            if let cid = state.categoryId, task.categoryId != cid { return false }

            // Assignee filter
            if let aid = state.assigneeId, task.assignedTo != aid { return false }

            // Company scope
            if let cid = state.companyId, task.companyId != cid { return false }
            if state.onlyPersonal && task.companyId != nil { return false }

            // Overdue filter
            if state.onlyOverdue && !task.isOverdue { return false }

            // Ownership scope
            if let me = currentUserId {
                let isCreatedByMe = task.createdBy == me
                let isSharedOrAssigned = task.assignedTo == me || task.createdBy != me
                if !state.createdByMe && isCreatedByMe && !isSharedOrAssigned { return false }
                if !state.sharedWithMe && !isCreatedByMe { return false }
            }

            // Search
            if !searchTerm.isEmpty {
                let haystack = [
                    task.title,
                    task.description ?? "",
                    task.categoryName ?? "",
                    task.projectName ?? "",
                    task.assignedFullName ?? "",
                    task.location ?? "",
                    task.creatorFullName ?? ""
                ].joined(separator: " ").lowercased()
                if !haystack.contains(searchTerm) { return false }
            }

            return true
        }
    }

    // MARK: - Stats

    func stats(from tasks: [TaskDetailed]) -> TaskStats {
        let active = tasks.filter { $0.status == .active }.count
        let upcoming = tasks.filter { $0.status == .upcoming }.count
        let completed = tasks.filter { $0.status == .completed }.count
        let onHold = tasks.filter { $0.status == .onHold }.count
        let overdue = tasks.filter { $0.isOverdue }.count
        let urgent = tasks.filter { $0.priority == .urgent && $0.status != .completed }.count
        let estHours = tasks.compactMap(\.estimatedHours).reduce(0, +)
        let actHours = tasks.compactMap(\.actualHours).reduce(0, +)

        return TaskStats(
            total: tasks.count,
            active: active,
            upcoming: upcoming,
            completed: completed,
            onHold: onHold,
            overdue: overdue,
            urgent: urgent,
            estimatedHours: estHours,
            actualHours: actHours
        )
    }

    func groupStats(from tasks: [TaskDetailed], by mode: TaskOrganizationMode) -> [TaskStats.GroupStat] {
        let groups = organize(tasks, by: mode)
        let total = max(tasks.count, 1)
        return groups.map { group in
            TaskStats.GroupStat(
                name: group.displayName,
                count: group.count,
                percentage: Double(group.count) / Double(total),
                overdue: group.tasks.filter(\.isOverdue).count
            )
        }
    }

    // MARK: - Helpers

    func priorityIcon(_ p: FezerTaskPriority) -> String {
        switch p {
        case .extreme: return "flame.fill"
        case .urgent: return "exclamationmark.triangle.fill"
        case .high: return "flag.fill"
        case .medium: return "flag"
        case .low: return "flag"
        }
    }

    func priorityColor(_ p: FezerTaskPriority) -> Color {
        switch p {
        case .extreme: return .red
        case .urgent: return .red
        case .high: return .orange
        case .medium: return .blue
        case .low: return .green
        }
    }

    func statusColor(_ s: FezerTaskStatus) -> Color {
        switch s {
        case .active: return .blue
        case .upcoming: return .orange
        case .completed: return .green
        case .onHold: return .yellow
        case .cancelled: return .red
        case .pendingCompletionReview: return .teal
        }
    }

    private func colorFromName(_ name: String) -> Color? {
        switch name.lowercased() {
        case "red": return .red
        case "orange": return .orange
        case "yellow": return .yellow
        case "green": return .green
        case "blue": return .blue
        case "purple": return .purple
        case "brown": return .brown
        case "gray", "grey": return .gray
        case "indigo": return .indigo
        case "teal": return .teal
        case "mint": return .mint
        case "pink": return .pink
        case "cyan": return .cyan
        default: return nil
        }
    }
}

// MARK: - Calendar Helper

private extension Calendar {
    func endOfDay(for date: Date) -> Date {
        var components = dateComponents([.year, .month, .day], from: date)
        components.hour = 23
        components.minute = 59
        components.second = 59
        return self.date(from: components) ?? date
    }
}
