import SwiftUI

/// A compact stats bar that shows high-level project metrics (attendance, tasks, teams, locations) and lives just above the tab bar
/// when Project Manager mode is active.
struct ProjectManagerStatsBar: View {
    // MARK: - Inputs
    let project: Project
    /// Actions forwarded to the parent so that tapping a card can present the corresponding sheet.
    var onShowAttendance: () -> Void = {}
    var onShowTasks: () -> Void = {}
    var onShowTeams: () -> Void = {}
    var onShowLocations: () -> Void = {}

    // MARK: - Child view models
    @StateObject private var tasksOverview: ProjectTasksOverviewViewModel
    @StateObject private var teamsOverview: ProjectTeamsOverviewViewModel
    @StateObject private var attendanceOverview: ProjectAttendanceOverviewViewModel
    @StateObject private var locationsOverview: ProjectLocationsOverviewViewModel

    // MARK: - Init
    init(project: Project,
         onShowAttendance: @escaping () -> Void = {},
         onShowTasks: @escaping () -> Void = {},
         onShowTeams: @escaping () -> Void = {},
         onShowLocations: @escaping () -> Void = {}) {
        self.project = project
        self.onShowAttendance = onShowAttendance
        self.onShowTasks = onShowTasks
        self.onShowTeams = onShowTeams
        self.onShowLocations = onShowLocations
        _tasksOverview = StateObject(wrappedValue: ProjectTasksOverviewViewModel(projectId: project.id))
        _teamsOverview = StateObject(wrappedValue: ProjectTeamsOverviewViewModel(projectId: project.id))
        _attendanceOverview = StateObject(wrappedValue: ProjectAttendanceOverviewViewModel(projectId: project.id))
        _locationsOverview = StateObject(wrappedValue: ProjectLocationsOverviewViewModel(projectId: project.id))
    }

    // MARK: - Body
    var body: some View {
        HStack(spacing: 8) {
            CompactStatCard(title: "ATTENDANCE", value: "\(attendanceOverview.presentCount)", action: onShowAttendance)
            CompactStatCard(title: "TASKS", value: "\(tasksOverview.totalTaskCount)", action: onShowTasks)
            CompactStatCard(title: "TEAMS", value: "\(teamsOverview.activeTeamsCount)", action: onShowTeams)
            CompactStatCard(title: "LOCATIONS", value: "\(locationsOverview.locationCount)", action: onShowLocations)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .task {
            await tasksOverview.loadTasksData()
            await teamsOverview.loadTeamsData()
            await attendanceOverview.loadAttendanceData()
            await locationsOverview.load()
        }
    }
}

// MARK: - Internal Compact Card
private struct CompactStatCard: View {
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.primary)
                Text(title)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Color(.systemGray5))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
} 