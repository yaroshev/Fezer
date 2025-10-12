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
    private let toolService = ToolTrackingService.shared
    private let supplyService = SupplyTrackingService.shared
    private let taskService = TaskService.shared

    init(projectId: UUID) {
        self.projectId = projectId
    }

    func load() async {
        if isLoading { return }
        isLoading = true

        do {
            var uniquePeopleIds = Set<UUID>()
            var totalInventoryValue: Double = 0
            var attentionItems: Int = 0

            // Load teams and members for people count
            await teamManager.loadProjectTeams(for: projectId)
            let assignments = teamManager.getProjectTeams(for: projectId)
            for assignment in assignments {
                await teamManager.loadTeamMembers(for: assignment.teamId)
                let members = teamManager.getTeamMembers(for: assignment.teamId)
                for member in members {
                    uniquePeopleIds.insert(member.userId)
                }
            }

            // Load tools for this project
            let tools = try await toolService.fetchTools(for: projectId)
            let toolsValue = tools.compactMap { $0.purchasePrice }.reduce(0, +)
            let toolsNeedingAttention = tools.filter { $0.status == .maintenance || $0.status == .lost }.count

            // Load supplies (stub currently returns all, filter by project)
            let supplies = try await supplyService.fetchSupplies()
            let suppliesForProject = supplies.filter { $0.projectId == projectId }
            let suppliesValue = suppliesForProject.compactMap { $0.purchasePrice }.reduce(0, +)
            let suppliesNeedingAttention = suppliesForProject.filter { $0.status == .maintenance || $0.status == .lost }.count

            // Load overdue tasks for attention
            let overdueTasks = try await taskService.getOverdueTasks(projectId: projectId)

            totalInventoryValue = toolsValue + suppliesValue
            attentionItems = toolsNeedingAttention + suppliesNeedingAttention + overdueTasks.count

            self.peopleCount = uniquePeopleIds.count
            self.inventoryTotalFormatted = Self.currencyString(from: totalInventoryValue)
            self.attentionCount = attentionItems
        } catch {
            // Fallback to zeroed stats on error
            self.peopleCount = 0
            self.inventoryTotalFormatted = "$0.00"
            self.attentionCount = 0
        }

        isLoading = false
    }

    private static func currencyString(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }
}


