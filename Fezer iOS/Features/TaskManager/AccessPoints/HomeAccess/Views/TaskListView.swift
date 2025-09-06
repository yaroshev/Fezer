import SwiftUI

// MARK: - Task List View
/// Home access point task list with task type switcher
struct TaskListView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = TasksOverviewViewModel()
    @State private var selectedTaskType: TaskType = .current
    @State private var selectedTask: TaskDetailed?
    @State private var showingCreateTask = false
    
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
        NavigationView {
            VStack(spacing: 0) {
                // Header with title
                headerSection
                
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
            .navigationBarHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if viewModel.canCreateTasks {
                        Button(action: { showingCreateTask = true }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                        }
                    }
                }
            }
            .sheet(isPresented: $showingCreateTask) {
                CreateTaskSheet()
            }
            .sheet(item: $selectedTask) { task in
                TaskDetailSheet(task: task)
            }
            .onAppear {
                Task {
                    await viewModel.loadTasksData()
                }
            }
            .refreshable {
                await viewModel.refreshTasksData()
            }
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            Text("My Tasks")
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
                    let completedTasks = viewModel.myCompletedTasks
                    if !completedTasks.isEmpty {
                        ForEach(completedTasks) { task in
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTask = task },
                                onTaskUpdate: {
                                    Task { await viewModel.refreshTasksData() }
                                }
                            )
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
                    let currentTasks =
                        Array(
                            Set(viewModel.overdueTasks + viewModel.myTasks.filter { $0.status == .active })
                        )
                        .sorted { first, second in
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
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTask = task },
                                onTaskUpdate: {
                                    Task { await viewModel.refreshTasksData() }
                                }
                            )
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
                    let upcomingTasks = viewModel.myTasks.filter { $0.status == .upcoming }
                    if !upcomingTasks.isEmpty {
                        ForEach(upcomingTasks) { task in
                            TaskRowView(
                                task: task,
                                user: AuthManager.shared.currentUser!,
                                onTaskTap: { selectedTask = task },
                                onTaskUpdate: {
                                    Task { await viewModel.refreshTasksData() }
                                }
                            )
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
} 