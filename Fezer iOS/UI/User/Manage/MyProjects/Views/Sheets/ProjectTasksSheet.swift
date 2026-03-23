import SwiftUI

// MARK: - Project Tasks Sheet
/// Shows tasks for a specific project with a switcher (History, Current, Upcoming).
struct ProjectTasksSheet: View {
    // Dependencies
    let project: Project
    @StateObject private var viewModel: ProjectTasksOverviewViewModel
    
    // UI State
    @State private var selectedTaskType: TaskType = .current
    @State private var selectedTask: TaskDetailed?
    @State private var showingCreateTask = false
    @State private var onlyMyTasks = false
    
    // Local Task Type Enum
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
    
    // Initialiser
    init(project: Project) {
        self.project = project
        _viewModel = StateObject(wrappedValue: ProjectTasksOverviewViewModel(projectId: project.id))
    }
    
    var body: some View {
        NavigationView {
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
            .navigationTitle("Project Tasks (\(viewModel.totalTaskCount))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if AuthManager.shared.currentUser != nil {
                        Button(action: { showingCreateTask = true }) {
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
            .sheet(isPresented: $showingCreateTask) {
                CreateTaskSheet(project: project)
            }
            // NavigationLink will be used in list instead of sheet
            .onAppear {
                Task { await viewModel.loadTasksData() }
            }
            .refreshable {
                await viewModel.refreshTasksData()
            }
        }
    }
    
    // MARK: - Subviews
    private var taskTypeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(TaskType.allCases, id: \.self) { type in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) { selectedTaskType = type }
                }) {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: type.icon).font(.system(size: 14, weight: .medium))
                            Text(type.rawValue).font(.system(size: 15, weight: .medium))
                        }
                        .foregroundColor(selectedTaskType == type ? .blue : .secondary)
                        Rectangle().fill(selectedTaskType == type ? Color.blue : Color.clear).frame(height: 2)
                    }
                }
                .frame(maxWidth: .infinity).padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 20).background(Color(.systemGroupedBackground))
    }
    
    private var loadingContent: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.2).tint(.blue)
            Text("Loading tasks...").font(.headline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var taskContent: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                switch selectedTaskType {
                case .history:
                    let baseHistory = viewModel.completedTasks
                    let historyTasks = onlyMyTasks ? baseHistory.filter { $0.assignedTo == AuthManager.shared.currentUser?.id } : baseHistory
                    if !historyTasks.isEmpty {
                        ForEach(historyTasks) { task in
                            if let user = AuthManager.shared.currentUser {
                                NavigationLink(destination: TaskDetailSheet(task: task)) {
                                    TaskRowView(
                                        task: task,
                                        user: user,
                                        onTaskTap: {},
                                        onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                        isTappable: false,
                                        allowsSwipeActions: false
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    } else { emptyState(icon: "checkmark.circle", title: "No history", message: "Completed tasks will appear here") }
                case .current:
                    let baseCurrent = Array(Set(viewModel.currentTasks))
                    let currentTasks = onlyMyTasks ? baseCurrent.filter { $0.assignedTo == AuthManager.shared.currentUser?.id } : baseCurrent
                    if !currentTasks.isEmpty {
                        ForEach(currentTasks) { task in
                            if let user = AuthManager.shared.currentUser {
                                NavigationLink(destination: TaskDetailSheet(task: task)) {
                                    TaskRowView(
                                        task: task,
                                        user: user,
                                        onTaskTap: {},
                                        onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                        isTappable: false,
                                        allowsSwipeActions: false
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    } else { emptyState(icon: "star.circle", title: "No current tasks", message: "You're all caught up!") }
                case .upcoming:
                    let baseUpcoming = viewModel.upcomingTasks
                    let upcoming = onlyMyTasks ? baseUpcoming.filter { $0.assignedTo == AuthManager.shared.currentUser?.id } : baseUpcoming
                    if !upcoming.isEmpty {
                        ForEach(upcoming) { task in
                            if let user = AuthManager.shared.currentUser {
                                NavigationLink(destination: TaskDetailSheet(task: task)) {
                                    TaskRowView(
                                        task: task,
                                        user: user,
                                        onTaskTap: {},
                                        onTaskUpdate: { Task { await viewModel.refreshTasksData() } },
                                        isTappable: false,
                                        allowsSwipeActions: false
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    } else { emptyState(icon: "calendar.circle", title: "No upcoming", message: "New tasks will appear here when scheduled") }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    private func emptyState(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon).font(.system(size: 48)).foregroundColor(.blue.opacity(0.6))
            Text(title).font(.title3).fontWeight(.semibold)
            Text(message).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
} 