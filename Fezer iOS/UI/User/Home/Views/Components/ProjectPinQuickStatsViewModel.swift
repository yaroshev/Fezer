import Foundation
import SwiftUI

@MainActor
final class ProjectPinQuickStatsViewModel: ObservableObject {
    let projectId: UUID

    @Published var peopleCount: Int = 0
    @Published var inventoryTotalFormatted: String = "$0.00"
    @Published var attentionCount: Int = 0
    @Published var isLoading: Bool = false

    private let teamManager = TeamManager.shared
    private let toolService = ToolService.shared
    private let taskService = TaskService.shared

    init(projectId: UUID) {
        self.projectId = projectId
    }

    func load() async {
        if isLoading { return }
        isLoading = true

        do {
            var uniquePeopleIds = Set<UUID>()

            await teamManager.loadProjectTeams(for: projectId)
            let assignments = teamManager.getProjectTeams(for: projectId)
            for assignment in assignments {
                await teamManager.loadTeamMembers(for: assignment.teamId)
                let members = teamManager.getTeamMembers(for: assignment.teamId)
                for member in members { uniquePeopleIds.insert(member.userId) }
            }

            let tools = try await toolService.fetch(for: projectId)
            let toolsValue = tools.compactMap(\.purchasePrice).reduce(0, +)
            let toolsAttention = tools.filter { $0.status == .maintenance || $0.status == .lost }.count

            let overdueTasks = try await taskService.getOverdueTasks(projectId: projectId)

            self.peopleCount = uniquePeopleIds.count
            self.inventoryTotalFormatted = Formatters.currency.string(from: NSNumber(value: toolsValue)) ?? "$0.00"
            self.attentionCount = toolsAttention + overdueTasks.count
        } catch {
            self.peopleCount = 0
            self.inventoryTotalFormatted = "$0.00"
            self.attentionCount = 0
        }

        isLoading = false
    }
}
