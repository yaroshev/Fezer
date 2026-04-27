import SwiftUI

// MARK: - Project Tasks Sheet
/// Project-scoped task list using the same **Now / Next** model as `TasksView`.
struct ProjectTasksSheet: View {
    let project: Project
    @StateObject private var viewModel: ProjectTasksOverviewViewModel

    @State private var selectedTab: TaskNowNextTab = .now
    @State private var selectedTask: TaskDetailed?
    @State private var onlyMyTasks = false

    private let toolbarControlSize: CGFloat = 44

    init(project: Project) {
        self.project = project
        _viewModel = StateObject(wrappedValue: ProjectTasksOverviewViewModel(projectId: project.id))
    }

    private var sourceTasks: [TaskDetailed] {
        var byId: [UUID: TaskDetailed] = [:]
        for t in viewModel.activeTasks + viewModel.overdueTasks + viewModel.upcomingTasks {
            byId[t.id] = t
        }
        return Array(byId.values)
    }

    private var filteredForTab: [TaskDetailed] {
        let base = selectedTab == .now ? TaskNowNextFilter.nowTasks(sourceTasks) : TaskNowNextFilter.nextTasks(sourceTasks)
        let mineFiltered: [TaskDetailed] = {
            guard onlyMyTasks, let uid = AuthManager.shared.currentUser?.id else { return base }
            return base.filter { $0.assignedTo == uid }
        }()
        return mineFiltered.sorted { a, b in
            let ad = a.dueDate ?? a.startDate ?? .distantFuture
            let bd = b.dueDate ?? b.startDate ?? .distantFuture
            if ad != bd { return ad < bd }
            return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tabSwitcherBody
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                Divider()
                if viewModel.isLoading {
                    loadingContent
                } else {
                    taskListContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Tasks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if AuthManager.shared.currentUser != nil {
                        Button(action: { Task { await quickCreateTaskInProject() } }) {
                            Image(systemName: "plus.circle.fill").font(.title3)
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Toggle(isOn: $onlyMyTasks) {
                        Text("Only mine")
                    }
                    .toggleStyle(SwitchToggleStyle(tint: .blue))
                }
            }
            .onAppear {
                Task { await viewModel.loadTasksData() }
            }
            .refreshable {
                await viewModel.refreshTasksData()
            }
            .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
                Task { await viewModel.refreshTasksData() }
            }
            .navigationDestination(item: $selectedTask) { task in
                TaskDetailSheet(
                    task: task,
                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                    showsModalDismissButton: false
                )
            }
        }
    }

    // MARK: - Now / Next switcher (matches `TasksView` toolbar)

    private var tabSwitcherBody: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            HStack(spacing: 0) {
                ForEach(TaskNowNextTab.allCases, id: \.self) { tab in
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 14, weight: .medium))
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(selectedTab == tab ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: toolbarControlSize - 8)
                        .background(
                            Group {
                                if selectedTab == tab {
                                    Capsule(style: .continuous)
                                        .fill(Color.blue)
                                }
                            }
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
        }
        .frame(width: 220, height: toolbarControlSize)
    }

    private var loadingContent: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.2).tint(.blue)
            Text("Loading tasks…").font(.headline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var taskListContent: some View {
        Group {
            if filteredForTab.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(filteredForTab) { task in
                        if let user = AuthManager.shared.currentUser {
                            TaskRowView(
                                task: task,
                                user: user,
                                onTaskTap: { selectedTask = task },
                                onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                isTappable: true,
                                allowsSwipeActions: false
                            )
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var emptyState: some View {
        let (icon, title, message): (String, String, String) = {
            switch selectedTab {
            case .now:
                return ("checkmark.circle", "Path clear", "No active work right now for this project")
            case .next:
                return ("arrow.right.circle", "Nothing ahead", "Scheduled tasks will appear here when their start is in the future")
            }
        }()
        return VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text(title)
                .font(.system(size: 17, weight: .semibold))
            Text(message)
                .font(.system(size: 14)).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func quickCreateTaskInProject() async {
        guard let userId = AuthManager.shared.currentUser?.id else { return }

        let fezerStatus: FezerTaskStatus = selectedTab == .now ? .active : .upcoming
        let v2Status = V2ObjectStatus(rawValue: fezerStatus.rawValue) ?? .active

        do {
            let store = Store.shared
            let orgId: UUID
            if let c = project.companyId {
                orgId = c
            } else {
                orgId = try await store.ensurePersonalOrgId()
            }
            let created = try await store.createTask(
                title: "New Task",
                orgId: orgId,
                description: nil,
                priority: .medium,
                status: v2Status,
                assignedTo: nil,
                projectId: project.id,
                categoryId: nil,
                parentTaskId: nil,
                createdBy: userId
            )
            await viewModel.loadTasksData(showBlockingLoader: false, ensureTaskId: created.id)
        } catch {
            #if DEBUG
            print("[ProjectTasksSheet] quick create failed: \(error.localizedDescription)")
            #endif
        }
    }
}
