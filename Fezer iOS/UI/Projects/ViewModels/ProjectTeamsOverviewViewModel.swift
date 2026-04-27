import Foundation
import SwiftUI

// MARK: - Sheet mode (what you're looking at)

enum ProjectTeamsSheetMode: String, CaseIterable {
    case all = "All"
    case scheduled = "Scheduled"

    var icon: String {
        switch self {
        case .all: return "person.3"
        case .scheduled: return "calendar"
        }
    }

    var explanation: String {
        switch self {
        case .all:
            return "Everyone with tasks assigned on this project."
        case .scheduled:
            return "People with dated, incomplete work on this project."
        }
    }
}

struct ProjectTeamTaskSummary: Identifiable {
    let id: UUID
    let title: String
    let startDate: Date?
    let dueDate: Date?
    let status: String

    init(obj: Obj) {
        id = obj.id
        title = obj.name
        startDate = obj.startDate
        dueDate = obj.dueDate
        status = obj.status
    }

    var isIncomplete: Bool {
        status != V2ObjectStatus.completed.rawValue
            && status != V2ObjectStatus.cancelled.rawValue
            && status != V2ObjectStatus.archived.rawValue
    }

    var isScheduledSlice: Bool {
        isIncomplete && (startDate != nil || dueDate != nil)
    }
}

struct ProjectPersonPresentation: Identifiable {
    var id: UUID { userId }
    let userId: UUID
    let displayName: String
    let tasks: [ProjectTeamTaskSummary]

    var hasScheduledWork: Bool { tasks.contains { $0.isScheduledSlice } }

    var scheduledTasks: [ProjectTeamTaskSummary] { tasks.filter { $0.isScheduledSlice } }

    var openTaskCount: Int { tasks.filter(\.isIncomplete).count }
}

@MainActor
final class ProjectTeamsOverviewViewModel: ObservableObject {
    private let store = Store.shared

    let projectId: UUID

    @Published private(set) var isLoading = false
    @Published private(set) var peoplePresentations: [ProjectPersonPresentation] = []

    init(project: Project) {
        self.projectId = project.id
    }

    var peopleCount: Int { peoplePresentations.count }

    func loadTeamsData() async {
        isLoading = true
        defer { isLoading = false }

        let taskObjs = (try? await store.objectsForProject(projectId, type: .task, limit: 500)) ?? []
        var byUser: [UUID: [Obj]] = [:]
        for t in taskObjs {
            if let u = t.assignedTo { byUser[u, default: []].append(t) }
        }

        var rows: [ProjectPersonPresentation] = []
        for uid in byUser.keys {
            let objs = byUser[uid] ?? []
            let summaries = objs.map { ProjectTeamTaskSummary(obj: $0) }
            let user = try? await store.lookupUser(uid)
            let name = user?.displayName ?? "Member"
            rows.append(ProjectPersonPresentation(
                userId: uid,
                displayName: name,
                tasks: summaries
            ))
        }

        peoplePresentations = rows.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    func refreshTeamsData() async { await loadTeamsData() }

    func presentations(for mode: ProjectTeamsSheetMode) -> [ProjectPersonPresentation] {
        switch mode {
        case .all: return peoplePresentations
        case .scheduled: return peoplePresentations.filter(\.hasScheduledWork)
        }
    }

    func count(for mode: ProjectTeamsSheetMode) -> Int { presentations(for: mode).count }
}
