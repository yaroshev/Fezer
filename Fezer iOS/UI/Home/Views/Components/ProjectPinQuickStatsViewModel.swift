import Foundation
import SwiftUI

@MainActor
final class ProjectPinQuickStatsViewModel: ObservableObject {
    let projectId: UUID

    @Published var peopleCount: Int = 0
    @Published var inventoryTotalFormatted: String = "$0.00"
    @Published var attentionCount: Int = 0
    @Published var isLoading: Bool = false

    private let store = Store.shared
    private let toolService = ToolService.shared

    init(projectId: UUID) {
        self.projectId = projectId
    }

    func load() async {
        if isLoading { return }
        isLoading = true

        do {
            var uniquePeopleIds = Set<UUID>()
            let taskObjs = (try? await store.objectsForProject(projectId, type: .task, limit: 500)) ?? []
            for t in taskObjs {
                if let u = t.assignedTo { uniquePeopleIds.insert(u) }
            }

            let tools = try await toolService.fetch(for: projectId)
            let toolsValue = tools.compactMap(\.purchasePrice).reduce(0, +)
            let toolsAttention = tools.filter { $0.itemStatus == .maintenance || $0.itemStatus == .lost }.count

            let taskStats = try await TaskEngine.statistics(createdBy: nil, projectId: projectId)

            self.peopleCount = uniquePeopleIds.count
            self.inventoryTotalFormatted = Formatters.currency.string(from: NSNumber(value: toolsValue)) ?? "$0.00"
            self.attentionCount = toolsAttention + taskStats.overdue
        } catch {
            self.peopleCount = 0
            self.inventoryTotalFormatted = "$0.00"
            self.attentionCount = 0
        }

        isLoading = false
    }
}
