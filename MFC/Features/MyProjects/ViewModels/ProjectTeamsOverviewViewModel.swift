import Foundation
import SwiftUI

@MainActor
final class ProjectTeamsOverviewViewModel: ObservableObject {
    // Dependencies
    private let teamManager = TeamManager.shared
    // Input
    let projectId: UUID
    // Published State
    @Published var isLoading = false
    @Published var assignments: [ProjectTeamAssignment] = []
    // Derived arrays
    var activeTeams: [ProjectTeamAssignment] { assignments } // Placeholder for future filtering
    var scheduledTeams: [ProjectTeamAssignment] { [] } // TODO: implement scheduled logic
    // Counts
    var totalTeamsCount: Int { assignments.count }
    var activeTeamsCount: Int { activeTeams.count }
    var scheduledTeamsCount: Int { scheduledTeams.count }

    init(projectId: UUID) { self.projectId = projectId }

    func loadTeamsData() async {
        isLoading = true
        await teamManager.loadProjectTeams(for: projectId)
        assignments = teamManager.getProjectTeams(for: projectId)
        isLoading = false
    }

    func refreshTeamsData() async { await loadTeamsData() }
} 