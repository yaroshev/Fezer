import SwiftUI

// MARK: - Task List View
/// Home access point task list with task type switcher
struct TaskListView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = TasksOverviewViewModel()
    @StateObject private var projectManager = ProjectManager.shared
    @State private var selectedTaskType: TaskType = .current
    @State private var selectedTask: TaskDetailed?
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
                taskContent
            }
        }
        .navigationTitle("Tasks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                HStack(spacing: 4) {
                    Menu {
                        Button("My Tasks") {
                            // default behavior already shows my tasks via view model
                        }
                        Button("Shared With Me") {
                            // temporarily navigate to Shared inline list via a sheet or future tab
                            // For now, filter: show only shared by replacing myTasks
                            Task { await viewModel.loadTasksData() }
                        }
                    } label: {
                        Label("Tasks", systemImage: "chevron.down.circle")
                            .font(.title3)
                    }
                    Button(action: { showingFilter = true }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.title3)
                    }
                    if viewModel.canCreateTasks {
                        Button(action: { showingCreateTask = true }) {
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
        .background(Color(.systemGroupedBackground))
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
    
    // MARK: - Task Content
    private var taskContent: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                switch selectedTaskType {
                case .history:
                    // Show completed tasks
                    let completedTasks = applyFilters(to: viewModel.myCompletedTasks)
                    if !completedTasks.isEmpty {
                        ForEach(completedTasks) { task in
                            NavigationLink(destination: TaskDetailSheet(task: task)) {
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: {},
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                    isTappable: false
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    } else {
                        emptyStateView(
                            icon: "checkmark.circle",
                            title: "No completed tasks yet",
                            message: "Tasks you complete will appear here"
                        )
                    }
                    
                case .current:
                    // Show current tasks (active + overdue combined)
                    let currentTasksRaw = Array(
                        Set(viewModel.overdueTasks + viewModel.myTasks.filter { $0.status == .active })
                    )
                    let currentTasks = applyFilters(to: currentTasksRaw).sorted { first, second in
                            // Sort overdue tasks first, then by due date
                            if first.isOverdue && !second.isOverdue {
                                return true
                            } else if !first.isOverdue && second.isOverdue {
                                return false
                            } else {
                                return (first.dueDate ?? Date.distantFuture) < (second.dueDate ?? Date.distantFuture)
                            }
                    }
                    
                    if !currentTasks.isEmpty {
                        ForEach(currentTasks) { task in
                            NavigationLink(destination: TaskDetailSheet(task: task)) {
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: {},
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                    isTappable: false
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    } else {
                        emptyStateView(
                            icon: "star.circle",
                            title: "No current tasks",
                            message: "You're all caught up!"
                        )
                    }
                    
                case .upcoming:
                    // Show upcoming tasks
                    let upcomingTasks = applyFilters(to: viewModel.myTasks.filter { $0.status == .upcoming })
                    if !upcomingTasks.isEmpty {
                        ForEach(upcomingTasks) { task in
                            NavigationLink(destination: TaskDetailSheet(task: task)) {
                                TaskRowView(
                                    task: task,
                                    user: AuthManager.shared.currentUser!,
                                    onTaskTap: {},
                                    onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                    isTappable: false
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    } else {
                        emptyStateView(
                            icon: "calendar.circle",
                            title: "No upcoming tasks",
                            message: "New tasks will appear here when scheduled"
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .background(Color(.systemGroupedBackground))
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
} 

// MARK: - Filters Types and View
struct TaskFilters: Equatable {
    var projectId: UUID? = nil
    var onlyUrgent: Bool = false
    var onlyOverdue: Bool = false
    var priorities: Set<FezerTaskPriority> = []
    var startDate: Date? = nil
    var endDate: Date? = nil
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