import SwiftUI

// MARK: - Task List View
struct TaskListView: View {
    let user: User
    
    @StateObject private var taskManager = TaskManager.shared
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var showingCreateTask = false
    @State private var showingFilters = false
    @State private var selectedTask: TaskDetailed?
    @State private var showingTaskDetail = false
    @State private var selectedSegment = 0 // 0: All, 1: My Tasks, 2: Overdue, 3: Urgent
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Task segment picker
                taskSegmentPicker
                
                // Task list content
                if taskManager.isLoading {
                    loadingView
                } else {
                    taskListContent
                }
            }
            .navigationTitle("Tasks")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        showingFilters = true
                    }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.title3)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if taskManager.canCreateTasks {
                        Button(action: {
                            showingCreateTask = true
                        }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                        }
                    }
                }
            }
            .searchable(text: $taskManager.searchText, prompt: "Search tasks...")
            .refreshable {
                await refreshData()
            }
            .sheet(isPresented: $showingCreateTask) {
                CreateTaskSheet()
            }
            .sheet(isPresented: $showingFilters) {
                TaskFiltersSheet()
            }
            .sheet(item: $selectedTask) { task in
                TaskDetailView(task: task)
            }
            .onAppear {
                Task {
                    await taskManager.initialize()
                    await loadAdditionalData()
                }
            }
            .alert("Error", isPresented: $taskManager.showingError) {
                Button("OK") {
                    taskManager.clearError()
                }
            } message: {
                Text(taskManager.errorMessage ?? "")
            }
        }
    }
    
    // MARK: - Task Segment Picker
    
    private var taskSegmentPicker: some View {
        VStack(spacing: 0) {
            Picker("Task View", selection: $selectedSegment) {
                Text("All").tag(0)
                Text("My Tasks").tag(1)
                Text("Overdue").tag(2)
                Text("Urgent").tag(3)
            }
            .pickerStyle(SegmentedPickerStyle())
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            
            // Task summary
            if let statistics = taskManager.taskStatistics {
                taskSummaryBar(statistics)
            }
            
            Divider()
        }
        .background(Color(.systemBackground))
        .onChange(of: selectedSegment) { _ in
            Task {
                await loadTasksForSelectedSegment()
            }
        }
    }
    
    // MARK: - Task Summary Bar
    
    private func taskSummaryBar(_ statistics: TaskStatistics) -> some View {
        HStack(spacing: 20) {
            StatisticItem(
                title: "Total",
                value: statistics.totalTasks,
                color: .primary
            )
            
            StatisticItem(
                title: "Active",
                value: statistics.inProgressTasks + statistics.notStartedTasks,
                color: .blue
            )
            
            StatisticItem(
                title: "Completed",
                value: statistics.completedTasks,
                color: .green
            )
            
            if statistics.overdueTasks > 0 {
                StatisticItem(
                    title: "Overdue",
                    value: statistics.overdueTasks,
                    color: .red
                )
            }
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.orange)
            
            Text("Loading tasks...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Task List Content
    
    private var taskListContent: some View {
        Group {
            if currentTasks.isEmpty {
                emptyStateView
            } else {
                taskList
            }
        }
    }
    
    // MARK: - Empty State View
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: emptyStateIcon)
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text(emptyStateTitle)
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(emptyStateMessage)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            if taskManager.canCreateTasks && selectedSegment == 0 {
                Button("Create First Task") {
                    showingCreateTask = true
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Task List
    
    private var taskList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(currentTasks, id: \.id) { task in
                    TaskRowView(
                        task: task,
                        user: user,
                        onTaskTap: {
                            selectedTask = task
                            showingTaskDetail = true
                        },
                        onTaskUpdate: {
                            Task {
                                await refreshData()
                            }
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }
    
    // MARK: - Computed Properties
    
    private var currentTasks: [TaskDetailed] {
        switch selectedSegment {
        case 1:
            return taskManager.myTasks
        case 2:
            return taskManager.overdueTasks
        case 3:
            return taskManager.urgentTasks
        default:
            return taskManager.filteredTasks
        }
    }
    
    private var emptyStateIcon: String {
        switch selectedSegment {
        case 1:
            return "person.crop.circle.badge.checkmark"
        case 2:
            return "clock.badge.exclamationmark"
        case 3:
            return "exclamationmark.triangle"
        default:
            return "checklist"
        }
    }
    
    private var emptyStateTitle: String {
        switch selectedSegment {
        case 1:
            return "No Tasks Assigned"
        case 2:
            return "No Overdue Tasks"
        case 3:
            return "No Urgent Tasks"
        default:
            return "No Tasks Yet"
        }
    }
    
    private var emptyStateMessage: String {
        switch selectedSegment {
        case 1:
            return "You don't have any tasks assigned to you right now. Check back later or contact your project manager."
        case 2:
            return "Great! All tasks are on schedule. Keep up the good work."
        case 3:
            return "No urgent tasks at the moment. Focus on your regular tasks."
        default:
            return "Start organizing your construction projects by creating your first task."
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadTasksForSelectedSegment() async {
        switch selectedSegment {
        case 1:
            await taskManager.loadMyTasks()
        case 2:
            await taskManager.loadOverdueTasks()
        case 3:
            await taskManager.loadUrgentTasks()
        default:
            await taskManager.loadTasks()
        }
    }
    
    private func refreshData() async {
        await taskManager.refreshAllData()
        await loadAdditionalData()
    }
    
    private func loadAdditionalData() async {
        await projectManager.loadProjects()
        // Load user data if needed for assignments
    }
}

// MARK: - Task Row View
struct TaskRowView: View {
    let task: TaskDetailed
    let user: User
    let onTaskTap: () -> Void
    let onTaskUpdate: () -> Void
    
    @StateObject private var taskManager = TaskManager.shared
    @State private var showingActionSheet = false
    @State private var isUpdating = false
    
    var body: some View {
        Button(action: onTaskTap) {
            VStack(spacing: 0) {
                // Main task content
                HStack(spacing: 12) {
                    // Status indicator
                    statusIndicator
                    
                    // Task content
                    VStack(alignment: .leading, spacing: 4) {
                        // Title and priority
                        HStack {
                            Text(task.title)
                                .font(.headline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                                .lineLimit(2)
                            
                            Spacer()
                            
                            PriorityBadge(priority: task.priority)
                        }
                        
                        // Description
                        if let description = task.description, !description.isEmpty {
                            Text(description)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }
                        
                        // Metadata row
                        metadataRow
                    }
                    
                    // Quick action button
                    if canPerformQuickActions {
                        quickActionButton
                    }
                }
                .padding(16)
                
                // Progress bar for in-progress tasks
                if task.status == .inProgress, let estimatedHours = task.estimatedHours, estimatedHours > 0 {
                    progressBar
                }
            }
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: task.isOverdue ? 2 : 0)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .actionSheet(isPresented: $showingActionSheet) {
            taskActionSheet
        }
        .disabled(isUpdating)
        .opacity(isUpdating ? 0.6 : 1.0)
    }
    
    // MARK: - Status Indicator
    
    private var statusIndicator: some View {
        Circle()
            .fill(statusColor)
            .frame(width: 12, height: 12)
            .overlay(
                Circle()
                    .stroke(statusColor.opacity(0.3), lineWidth: 8)
                    .scaleEffect(task.isOverdue ? 1.5 : 1.0)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: task.isOverdue)
            )
    }
    
    // MARK: - Metadata Row
    
    private var metadataRow: some View {
        HStack(spacing: 12) {
            // Category
            if let categoryName = task.categoryName {
                HStack(spacing: 4) {
                    if let categoryIcon = task.categoryIcon {
                        Image(systemName: categoryIcon)
                            .font(.caption)
                            .foregroundColor(categoryColor)
                    }
                    
                    Text(categoryName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Project
            if let projectName = task.projectName {
                HStack(spacing: 4) {
                    Image(systemName: "building.2")
                        .font(.caption)
                        .foregroundColor(.blue)
                    
                    Text(projectName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Due date
            if let dueDate = task.dueDate {
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.caption)
                        .foregroundColor(task.isOverdue ? .red : .secondary)
                    
                    Text(formatDueDate(dueDate))
                        .font(.caption)
                        .foregroundColor(task.isOverdue ? .red : .secondary)
                        .fontWeight(task.isOverdue ? .semibold : .regular)
                }
            }
        }
    }
    
    // MARK: - Quick Action Button
    
    private var quickActionButton: some View {
        Button(action: {
            showingActionSheet = true
        }) {
            Image(systemName: "ellipsis")
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 32, height: 32)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(16)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Progress Bar
    
    private var progressBar: some View {
        VStack(spacing: 0) {
            Divider()
            
            HStack {
                Text("Progress")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if let actualHours = task.actualHours, let estimatedHours = task.estimatedHours {
                    Text("\(actualHours, specifier: "%.1f")h / \(estimatedHours, specifier: "%.1f")h")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            
            if let estimatedHours = task.estimatedHours, estimatedHours > 0 {
                let progress = (task.actualHours ?? 0) / estimatedHours
                
                ProgressView(value: min(progress, 1.0))
                    .tint(progress > 1.0 ? .red : .blue)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
    }
    
    // MARK: - Action Sheet
    
    private var taskActionSheet: ActionSheet {
        var buttons: [ActionSheet.Button] = []
        
        // Complete task action
        if task.status != .completed && (task.assignedTo == user.id || taskManager.canManageTasks) {
            buttons.append(.default(Text("Mark Complete")) {
                Task {
                    await completeTask()
                }
            })
        }
        
        // Assign to me action
        if task.assignedTo != user.id && task.status != .completed {
            buttons.append(.default(Text("Assign to Me")) {
                Task {
                    await assignToMe()
                }
            })
        }
        
        // View details action
        buttons.append(.default(Text("View Details")) {
            onTaskTap()
        })
        
        // Cancel action
        buttons.append(.cancel())
        
        return ActionSheet(
            title: Text(task.title),
            message: Text("Choose an action"),
            buttons: buttons
        )
    }
    
    // MARK: - Computed Properties
    
    private var statusColor: Color {
        switch task.status {
        case .notStarted:
            return .gray
        case .inProgress:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        case .cancelled:
            return .red
        }
    }
    
    private var categoryColor: Color {
        if let categoryColor = task.categoryColor {
            return Color(categoryColor)
        }
        return .gray
    }
    
    private var borderColor: Color {
        if task.isOverdue {
            return .red
        }
        return .clear
    }
    
    private var canPerformQuickActions: Bool {
        return task.assignedTo == user.id || taskManager.canManageTasks
    }
    
    // MARK: - Helper Methods
    
    private func formatDueDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        let today = Date()
        let calendar = Calendar.current
        
        if calendar.isDate(date, inSameDayAs: today) {
            return "Today"
        } else if calendar.isDate(date, inSameDayAs: calendar.date(byAdding: .day, value: 1, to: today) ?? today) {
            return "Tomorrow"
        } else if calendar.isDate(date, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: today) ?? today) {
            return "Yesterday"
        } else if calendar.isDate(date, equalTo: today, toGranularity: .weekOfYear) {
            formatter.dateFormat = "EEE"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }
    
    private func completeTask() async {
        isUpdating = true
        
        let success = await taskManager.completeTask(task)
        
        if success {
            onTaskUpdate()
        }
        
        isUpdating = false
    }
    
    private func assignToMe() async {
        isUpdating = true
        
        let success = await taskManager.assignTask(task, to: user.id)
        
        if success {
            onTaskUpdate()
        }
        
        isUpdating = false
    }
}

// MARK: - Statistic Item
struct StatisticItem: View {
    let title: String
    let value: Int
    let color: Color
    
    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Preview
struct TaskListView_Previews: PreviewProvider {
    static var previews: some View {
        TaskListView(user: User(
            id: UUID(),
            email: "test@example.com",
            firstName: "Test",
            lastName: "User",
            role: .employee
        ))
    }
} 