import Foundation
import SwiftUI

// MARK: - Task Organization Mode

enum TaskOrganizationMode: String, CaseIterable {
    case ownership
    case priority
    case project
    case category
    case assignee
    case team
    case status
    case dueDate
    case location

    var displayName: String {
        switch self {
        case .ownership: return "Tasks by Ownership"
        case .priority: return "By Priority"
        case .project: return "By Project"
        case .category: return "By Category"
        case .assignee: return "By Assignee"
        case .team: return "By Team"
        case .status: return "By Status"
        case .dueDate: return "By Due Date"
        case .location: return "By Location"
        }
    }

    var icon: String {
        switch self {
        case .ownership: return "person.2.fill"
        case .priority: return "flag.fill"
        case .project: return "building.2"
        case .category: return "folder.fill"
        case .assignee: return "person.fill"
        case .team: return "person.3.fill"
        case .status: return "circle.inset.filled"
        case .dueDate: return "calendar"
        case .location: return "mappin.and.ellipse"
        }
    }
}

// MARK: - Task ownership subgroup (company lists)

struct TaskOwnershipPartition: Identifiable {
    var id: String { key }
    let key: String
    let displayName: String
    let icon: String
    let tasks: [TaskDetailed]

    var count: Int { tasks.count }
}

// MARK: - Task Group

struct TaskGroup: Identifiable {
    let id: String
    let displayName: String
    var icon: String?
    var tint: Color?
    let tasks: [TaskDetailed]
    /// When both “I created” and “from others” exist under a company, tasks are shown under these collapsible rows instead of one flat list.
    var ownershipPartitions: [TaskOwnershipPartition]?

    var count: Int { tasks.count }

    init(
        key: String,
        displayName: String,
        icon: String? = nil,
        tint: Color? = nil,
        tasks: [TaskDetailed],
        ownershipPartitions: [TaskOwnershipPartition]? = nil
    ) {
        self.id = key
        self.displayName = displayName
        self.icon = icon
        self.tint = tint
        self.tasks = tasks
        self.ownershipPartitions = ownershipPartitions
    }
}

// MARK: - Task Filter State

class TaskFilterState: ObservableObject {
    @Published var searchText = ""
    @Published var organizationMode: TaskOrganizationMode = .ownership
    /// All statuses selected matches inventory/tools: no status narrowing.
    @Published var selectedStatuses: Set<FezerTaskStatus> = Set(FezerTaskStatus.allCases)
    @Published var selectedPriorities: Set<FezerTaskPriority> = Set(FezerTaskPriority.allCases)
    @Published var projectId: UUID?
    @Published var categoryId: UUID?
    @Published var assigneeId: UUID?
    @Published var teamId: UUID?
    @Published var companyId: UUID?
    @Published var onlyPersonal: Bool = false
    @Published var onlyOverdue: Bool = false
    @Published var createdByMe: Bool = true
    @Published var sharedWithMe: Bool = true

    var hasActiveFilters: Bool {
        !searchText.isEmpty
        || organizationMode != .ownership
        || selectedStatuses != Set(FezerTaskStatus.allCases)
        || selectedPriorities != Set(FezerTaskPriority.allCases)
        || projectId != nil
        || categoryId != nil
        || assigneeId != nil
        || teamId != nil
        || companyId != nil
        || onlyPersonal
        || onlyOverdue
        || !createdByMe
        || !sharedWithMe
    }

    func clearFilters() {
        searchText = ""
        organizationMode = .ownership
        selectedStatuses = Set(FezerTaskStatus.allCases)
        selectedPriorities = Set(FezerTaskPriority.allCases)
        projectId = nil
        categoryId = nil
        assigneeId = nil
        teamId = nil
        companyId = nil
        onlyPersonal = false
        onlyOverdue = false
        createdByMe = true
        sharedWithMe = true
    }
}

// MARK: - Task Stats

struct TaskStats {
    let total: Int
    let active: Int
    let upcoming: Int
    let completed: Int
    let onHold: Int
    let overdue: Int
    let urgent: Int
    let estimatedHours: Double
    let actualHours: Double

    var completionRate: Double {
        guard total > 0 else { return 0 }
        return Double(completed) / Double(total)
    }

    var overdueRate: Double {
        let open = active + upcoming
        guard open > 0 else { return 0 }
        return Double(overdue) / Double(open)
    }

    struct GroupStat: Identifiable {
        var id: String { name }
        let name: String
        let count: Int
        let percentage: Double
        let overdue: Int
    }
}
