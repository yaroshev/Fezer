import SwiftUI

// MARK: - Task List View
/// Home access point task list with task type switcher
struct TaskListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel = TasksOverviewViewModel()
    @StateObject private var projectManager = ProjectManager.shared
    @State private var selectedTaskType: TaskType = .current
    @State private var selectedTask: TaskDetailed?
    @State private var selectedTaskId: UUID?
    @State private var showingCreateTask = false
    @State private var showingFilter = false
    @State private var filters = TaskFilters()
    
    enum TaskType: String, CaseIterable {
        case history = "History"
        case current = "Current"
        case upcoming = "Coming Up"
        
        var icon: String {
            switch self {
            case .history: return "clock.arrow.circlepath"
            case .current: return "star.fill"
            case .upcoming: return "calendar"
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Task type switcher
            taskTypeSwitcher
            
            Divider()
            
            // Content
            if viewModel.isLoading {
                loadingContent
            } else {
                tasksList(for: selectedTaskType)
            }
        }
        .navigationTitle("Tasks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground), for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                HStack(spacing: 4) {
                    Button(action: { showingFilter = true }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.title3)
                    }
                    if viewModel.canCreateTasks {
                        Button(action: { Task { await quickCreateTask() } }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingCreateTask) {
            CreateTaskSheet()
        }
        .sheet(isPresented: $showingFilter) {
            NavigationView {
                TaskFiltersView(
                    filters: $filters,
                    projects: projectManager.projects,
                    onDone: { showingFilter = false },
                    onClear: { filters = TaskFilters() }
                )
                .navigationTitle("Filters")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        // Navigate to details instead of sheet
        .onAppear {
            Task {
                await viewModel.loadTasksData()
                if projectManager.projects.isEmpty {
                    await projectManager.loadProjects()
                }
            }
        }
        .refreshable {
            await viewModel.refreshTasksData()
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            Text("Tasks")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Spacer()
            
            if viewModel.canCreateTasks {
                Button(action: { showingCreateTask = true }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }
    
    // MARK: - Task Type Switcher
    private var taskTypeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(TaskType.allCases, id: \.self) { type in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTaskType = type
                    }
                }) {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: type.icon)
                                .font(.system(size: 14, weight: .medium))
                            Text(type.rawValue)
                                .font(.system(size: 15, weight: .medium))
                        }
                        .foregroundColor(selectedTaskType == type ? .blue : .secondary)
                        
                        Rectangle()
                            .fill(selectedTaskType == type ? Color.blue : Color.clear)
                            .frame(height: 2)
                            .animation(.easeInOut(duration: 0.2), value: selectedTaskType)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 20)
        .background(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground))
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy), abs(dx) > 40 else { return }
                    if dx < 0 { moveTab(direction: +1) } else { moveTab(direction: -1) }
                }
        )
    }
    
    // MARK: - Loading Content
    private var loadingContent: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.blue)
            Text("Loading tasks...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Per-tab list content
    private func tasksList(for type: TaskType) -> some View {
        List {
            switch type {
            case .history:
                // Show completed tasks (created by me OR shared with me)
                let completedTasks = applyFilters(to: unionTasks(for: .history))
                if !completedTasks.isEmpty {
                    ForEach(completedTasks) { task in
                        ZStack {
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTaskId = task.id },
                                onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                isTappable: true,
                                isSharedWithMe: isShared(task)
                            )
                            NavigationLink(destination: TaskDetailSheet(task: task), tag: task.id, selection: $selectedTaskId) { EmptyView() }
                                .hidden()
                        }
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                        .listRowBackground(Color(.systemGroupedBackground))
                    }
                } else {
                    emptyStateView(
                        icon: "checkmark.circle",
                        title: "No completed tasks yet",
                        message: "Tasks you complete will appear here"
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color(.systemGroupedBackground))
                }
                
            case .current:
                // Show current tasks (active + overdue combined) from union
                let currentTasks = applyFilters(to: unionTasks(for: .current)).sorted { first, second in
                    if first.isOverdue && !second.isOverdue { return true }
                    if !first.isOverdue && second.isOverdue { return false }
                    return (first.dueDate ?? Date.distantFuture) < (second.dueDate ?? Date.distantFuture)
                }
                
                if !currentTasks.isEmpty {
                    ForEach(currentTasks) { task in
                        ZStack {
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTaskId = task.id },
                                onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                isTappable: true,
                                isSharedWithMe: isShared(task)
                            )
                            NavigationLink(destination: TaskDetailSheet(task: task), tag: task.id, selection: $selectedTaskId) { EmptyView() }
                                .hidden()
                        }
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 6, trailing: 12))
                        .listRowBackground(Color(.systemGroupedBackground))
                    }
                } else {
                    emptyStateView(
                        icon: "star.circle",
                        title: "No current tasks",
                        message: "You're all caught up!"
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color(.systemGroupedBackground))
                }
                
            case .upcoming:
                // Show upcoming tasks from union
                let upcomingTasks = applyFilters(to: unionTasks(for: .upcoming))
                if !upcomingTasks.isEmpty {
                    ForEach(upcomingTasks) { task in
                        ZStack {
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTaskId = task.id },
                                onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                isTappable: true,
                                isSharedWithMe: isShared(task)
                            )
                            NavigationLink(destination: TaskDetailSheet(task: task), tag: task.id, selection: $selectedTaskId) { EmptyView() }
                                .hidden()
                        }
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 18, leading: 12, bottom: 6, trailing: 12))
                        .listRowBackground(Color(.systemGroupedBackground))
                    }
                } else {
                    emptyStateView(
                        icon: "calendar.circle",
                        title: "No upcoming tasks",
                        message: "New tasks will appear here when scheduled"
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color(.systemGroupedBackground))
                }
            }
        }
        .listStyle(PlainListStyle())
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        // Full-screen horizontal swipe to switch tabs (low priority so row swipeActions win)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    // Only react to horizontal swipes with sufficient magnitude
                    guard abs(dx) > abs(dy), abs(dx) > 80 else { return }
                    if dx < 0 {
                        moveTab(direction: +1) // swipe left → next tab
                    } else {
                        moveTab(direction: -1) // swipe right → previous tab
                    }
                }
        )
    }

    private func moveTab(direction: Int) {
        let all = TaskType.allCases
        guard let idx = all.firstIndex(of: selectedTaskType) else { return }
        let newIdx = max(0, min(all.count - 1, idx + direction))
        guard newIdx != idx else { return }
        withAnimation(.easeInOut(duration: 0.2)) { selectedTaskType = all[newIdx] }
    }

    // MARK: - Quick Create
    private func quickCreateTask() async {
        guard let user = AuthManager.shared.currentUser else { return }

        let status: FezerTaskStatus = {
            switch selectedTaskType {
            case .current: return .active
            case .upcoming: return .upcoming
            case .history: return .completed
            }
        }()

        let now = Date()

        let draft = TaskDetailed(
            id: UUID(),
            title: "New Task",
            description: nil,
            categoryId: nil,
            projectId: nil,
            priority: .medium,
            status: status,
            assignedTo: nil,
            createdBy: user.id,
            dueDate: nil,
            completedAt: status == .completed ? now : nil,
            estimatedHours: nil,
            actualHours: nil,
            location: nil,
            safetyRequirements: nil,
            materialsNeeded: nil,
            dependencies: nil,
            createdAt: now,
            updatedAt: nil,
            isActive: true,
            categoryName: nil,
            categoryColor: nil,
            categoryIcon: nil,
            projectName: nil,
            assignedFullName: nil,
            creatorFullName: user.displayName
        )

        // Optimistic UI insert based on selected tab
        switch selectedTaskType {
        case .history:
            viewModel.myCompletedTasks.insert(draft, at: 0)
        case .current, .upcoming:
            viewModel.myTasks.insert(draft, at: 0)
        }

        do {
            let newTask = FezerTask(
                title: draft.title,
                description: nil,
                categoryId: nil,
                projectId: nil,
                priority: .medium,
                status: status,
                assignedTo: nil,
                assignedTeams: [],
                createdBy: user.id,
                dueDate: nil,
                completedAt: status == .completed ? now : nil,
                estimatedHours: nil,
                actualHours: nil,
                location: nil,
                safetyRequirements: nil,
                materialsNeeded: nil,
                dependencies: nil,
                instructions: nil
            )

            let _ = try await TaskService.shared.createTask(newTask)
            await viewModel.refreshTasksData()
        } catch {
            // Optionally handle rollback or error UI
        }
    }
    
    private func emptyStateView(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundColor(.blue.opacity(0.6))
            
            Text(title)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
    
    // MARK: - Filtering
    private func applyFilters(to tasks: [TaskDetailed]) -> [TaskDetailed] {
        tasks.filter { task in
            if let projectId = filters.projectId, task.projectId != projectId { return false }
            if filters.onlyUrgent && task.priority != .urgent { return false }
            if !filters.priorities.isEmpty && !filters.priorities.contains(task.priority) { return false }
            if filters.onlyOverdue && !task.isOverdue { return false }
            if let start = filters.startDate {
                if let due = task.dueDate {
                    if due < start { return false }
                }
            }
            if let end = filters.endDate {
                if let due = task.dueDate {
                    if due > end { return false }
                }
            }
            return true
        }
    }

    // MARK: - Union helpers
    private func unionTasks(for type: TaskType) -> [TaskDetailed] {
        guard let me = AuthManager.shared.currentUser else { return [] }
        let sharedIds = Set(viewModel.sharedWithMe.map { $0.id })
        
        func matchesType(_ task: TaskDetailed) -> Bool {
            switch type {
            case .history:
                return task.status == .completed
            case .current:
                return task.status == .active || task.isOverdue
            case .upcoming:
                return task.status == .upcoming
            }
        }
        
        var pool: [TaskDetailed] = []
        if filters.createdByMe {
            pool += viewModel.createdByMe.filter(matchesType)
        }
        if filters.sharedWithMe {
            // Explicitly shared collaborators
            pool += viewModel.sharedWithMe.filter(matchesType)
            // Plus tasks assigned to me but created by others
            pool += viewModel.myTasks.filter { matchesType($0) && $0.assignedTo == me.id && $0.createdBy != me.id }
            // Include overdue assigned to me and not mine
            pool += viewModel.overdueTasks.filter { matchesType($0) && $0.assignedTo == me.id && $0.createdBy != me.id }
        }
        // Deduplicate by id
        var seen = Set<UUID>()
        var unique: [TaskDetailed] = []
        for t in pool {
            if !seen.contains(t.id) { seen.insert(t.id); unique.append(t) }
        }
        return unique
    }
    
    private func isShared(_ task: TaskDetailed) -> Bool {
        guard let me = AuthManager.shared.currentUser else { return false }
        if task.createdBy == me.id { return false }
        let sharedIds = Set(viewModel.sharedWithMe.map { $0.id })
        if sharedIds.contains(task.id) { return true }
        if task.assignedTo == me.id { return true }
        return false
    }
} 

// MARK: - Filters Types and View
struct TaskFilters: Equatable {
    var projectId: UUID? = nil
    var onlyUrgent: Bool = false
    var onlyOverdue: Bool = false
    var priorities: Set<FezerTaskPriority> = []
    var startDate: Date? = nil
    var endDate: Date? = nil
    var createdByMe: Bool = true
    var sharedWithMe: Bool = true
}

struct TaskFiltersView: View {
    @Binding var filters: TaskFilters
    let projects: [Project]
    let onDone: () -> Void
    let onClear: () -> Void

    @State private var selectedProjectId: UUID = UUID()
    @State private var startEnabled: Bool = false
    @State private var endEnabled: Bool = false
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date()

    var body: some View {
        let allProjectsId = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
        Form {
            Section(header: Text("Include")) {
                Toggle("Created by me", isOn: $filters.createdByMe)
                Toggle("Shared with me", isOn: $filters.sharedWithMe)
            }
            Section(header: Text("Project")) {
                Picker("Project", selection: $selectedProjectId) {
                    Text("All Projects").tag(allProjectsId)
                    ForEach(projects) { project in
                        Text(project.name).tag(project.id)
                    }
                }
            }

            Section(header: Text("Date Range")) {
                Toggle("From", isOn: $startEnabled)
                DatePicker("", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .disabled(!startEnabled)
                Toggle("To", isOn: $endEnabled)
                DatePicker("", selection: $endDate, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .disabled(!endEnabled)
                Button("Clear Dates") {
                    startEnabled = false
                    endEnabled = false
                }
            }

            Section(header: Text("Priority")) {
                ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                    Toggle(isOn: Binding(
                        get: { filters.priorities.contains(p) },
                        set: { isOn in
                            if isOn { filters.priorities.insert(p) } else { filters.priorities.remove(p) }
                        }
                    )) {
                        Text(p.displayName.capitalized)
                    }
                }
            }

            Section(header: Text("Quick Filters")) {
                Toggle("Urgent only", isOn: $filters.onlyUrgent)
                Toggle("Overdue only", isOn: $filters.onlyOverdue)
            }
        }
        .onAppear {
            let allId = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
            selectedProjectId = filters.projectId ?? allId
            if let s = filters.startDate { startEnabled = true; startDate = s } else { startEnabled = false }
            if let e = filters.endDate { endEnabled = true; endDate = e } else { endEnabled = false }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Clear") { onClear() }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") {
                    let allId = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
                    filters.projectId = (selectedProjectId == allId) ? nil : selectedProjectId
                    filters.startDate = startEnabled ? startDate : nil
                    filters.endDate = endEnabled ? endDate : nil
                    onDone()
                }
            }
        }
    }
}

// MARK: - Inline Tasks (Embeddable)
/// Lightweight, embeddable tasks view for inline use within boards (no NavigationView)
struct TasksInlineView: View {
    @StateObject private var viewModel = TasksOverviewViewModel()
    let selectedTaskType: TaskListView.TaskType
    @State private var selectedTask: TaskDetailed?

    var body: some View {
        VStack(spacing: 12) {
            // Content (no ScrollView to avoid nesting)
            LazyVStack(spacing: 12) {
                if viewModel.isLoading {
                    VStack(spacing: 10) {
                        ProgressView().tint(.blue)
                        Text("Loading tasks...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    switch selectedTaskType {
                    case .history:
                        let completedTasks = viewModel.myCompletedTasks
                        if completedTasks.isEmpty {
                            emptyState(icon: "checkmark.circle", title: "No completed tasks yet", message: "Tasks you complete will appear here")
                        } else {
                            ForEach(completedTasks) { task in
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: { selectedTask = task },
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } }
                                )
                            }
                        }
                    case .current:
                        let currentTasks = Array(Set(viewModel.overdueTasks + viewModel.myTasks.filter { $0.status == .active }))
                            .sorted { first, second in
                                if first.isOverdue && !second.isOverdue { return true }
                                if !first.isOverdue && second.isOverdue { return false }
                                return (first.dueDate ?? Date.distantFuture) < (second.dueDate ?? Date.distantFuture)
                            }
                        if currentTasks.isEmpty {
                            emptyState(icon: "star.circle", title: "No current tasks", message: "You're all caught up!")
                        } else {
                            ForEach(currentTasks) { task in
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: { selectedTask = task },
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } }
                                )
                            }
                        }
                    case .upcoming:
                        let upcomingTasks = viewModel.myTasks.filter { $0.status == .upcoming }
                        if upcomingTasks.isEmpty {
                            emptyState(icon: "calendar.circle", title: "No upcoming tasks", message: "New tasks will appear here when scheduled")
                        } else {
                            ForEach(upcomingTasks) { task in
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: { selectedTask = task },
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } }
                                )
                            }
                        }
                    }
                }
            }

        }
        // Remove extra horizontal padding; container supplies it
        .padding(.horizontal, 0)
        .padding(.vertical, 0)
        .background(Color.clear)
        .task { await viewModel.loadTasksData() }
        .refreshable { await viewModel.refreshTasksData() }
        // NavigationLink used instead of sheet for task details
    }

    private func emptyState(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 36)).foregroundColor(.blue.opacity(0.6))
            Text(title).font(.subheadline).fontWeight(.semibold)
            Text(message).font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}