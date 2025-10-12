import SwiftUI

struct ProjectPinQuickStatsCard: View {
    let project: Project
    var onNavigate: (String) -> Void = { _ in }
    var onViewProject: (Project) -> Void = { _ in }
    var onTapPeople: () -> Void = {}
    var onTapInventory: () -> Void = {}
    var onTapAttention: () -> Void = {}

    @StateObject private var vm: ProjectPinQuickStatsViewModel

    init(project: Project,
         onNavigate: @escaping (String) -> Void = { _ in },
         onViewProject: @escaping (Project) -> Void = { _ in },
         onTapPeople: @escaping () -> Void = {},
         onTapInventory: @escaping () -> Void = {},
         onTapAttention: @escaping () -> Void = {}) {
        self.project = project
        self.onNavigate = onNavigate
        self.onViewProject = onViewProject
        self.onTapPeople = onTapPeople
        self.onTapInventory = onTapInventory
        self.onTapAttention = onTapAttention
        _vm = StateObject(wrappedValue: ProjectPinQuickStatsViewModel(projectId: project.id))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProjectPinCardView(
                project: project,
                onNavigate: onNavigate,
                onViewProject: onViewProject,
                peopleCount: vm.peopleCount,
                inventoryTotalFormatted: vm.inventoryTotalFormatted,
                attentionCount: vm.attentionCount,
                onTapPeople: onTapPeople,
                onTapInventory: onTapInventory,
                onTapAttention: onTapAttention
            )

            EmptyView()
        }
        .task { await vm.load() }
    }
}


