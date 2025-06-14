import SwiftUI

// MARK: - Task Management Widget
struct TaskManagementWidget: View {
    @StateObject private var taskManager = TaskManager.shared
    @StateObject private var authManager = AuthManager.shared
    
    let onTaskWidgetTap: () -> Void
    
    @State private var isLoading = true
    @State private var showingTaskSheet = false
    
    var body: some View {
        Button(action: onTaskWidgetTap) {
            VStack(spacing: 12) {
                // Header
                HStack {
                    Image(systemName: "checklist")
                        .font(.title2)
                        .foregroundColor(.orange)
                    
                    Text("My Tasks")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Quick add button for eligible users
                    if taskManager.canCreateTasks {
                        Button(action: {
                            showingTaskSheet = true
                        }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundColor(.orange)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                
                // Content
                if isLoading {
                    loadingContent
                } else {
                    taskContent
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
        .onAppear {
            Task {
                await loadTaskData()
            }
        }
        .sheet(isPresented: $showingTaskSheet) {
            CreateTaskSheet()
        }
    }
    
    // MARK: - Loading Content
    
    private var loadingContent: some View {
        VStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.8)
                .tint(.orange)
            
            Text("Loading tasks...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Task Content
    
    private var taskContent: some View {
        VStack(spacing: 8) {
            if taskManager.myTasks.isEmpty && taskManager.overdueTasks.isEmpty {
                emptyStateContent
            } else {
                taskSummaryContent
            }
        }
    }
    
    // MARK: - Empty State Content
    
    private var emptyStateContent: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle")
                .font(.title2)
                .foregroundColor(.green)
            
            Text("All caught up!")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            Text("No pending tasks")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Task Summary Content
    
    private var taskSummaryContent: some View {
        VStack(spacing: 8) {
            // Task counts
            HStack(spacing: 16) {
                TaskCountBadge(
                    count: taskManager.myTasks.filter { $0.status != .completed }.count,
                    label: "Active",
                    color: .blue
                )
                
                if !taskManager.overdueTasks.isEmpty {
                    TaskCountBadge(
                        count: taskManager.overdueTasks.count,
                        label: "Overdue",
                        color: .red
                    )
                }
                
                if !taskManager.urgentTasks.isEmpty {
                    TaskCountBadge(
                        count: taskManager.urgentTasks.count,
                        label: "Urgent",
                        color: .orange
                    )
                }
                
                Spacer()
            }
            
            // Next task or priority info
            if let nextTask = getNextPriorityTask() {
                nextTaskPreview(nextTask)
            }
            
            // Action indicator
            HStack {
                Text("Tap to view all tasks")
                    .font(.caption)
                    .foregroundColor(.orange)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }
    
    // MARK: - Next Task Preview
    
    private func nextTaskPreview(_ task: TaskDetailed) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("NEXT:")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                PriorityBadge(priority: task.priority)
            }
            
            Text(task.title)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .lineLimit(1)
            
            if let dueDate = task.dueDate {
                Text("Due: \(formatShortDate(dueDate))")
                    .font(.caption2)
                    .foregroundColor(task.isOverdue ? .red : .secondary)
            }
        }
        .padding(8)
        .background(Color(.systemGray6))
        .cornerRadius(6)
    }
    
    // MARK: - Helper Methods
    
    private func loadTaskData() async {
        isLoading = true
        
        async let myTasksTask = taskManager.loadMyTasks()
        async let overdueTask = taskManager.loadOverdueTasks()
        async let urgentTask = taskManager.loadUrgentTasks()
        
        await myTasksTask
        await overdueTask
        await urgentTask
        
        isLoading = false
    }
    
    private func getNextPriorityTask() -> TaskDetailed? {
        // Get the next highest priority active task
        let activeTasks = taskManager.myTasks.filter { $0.status != .completed && $0.status != .cancelled }
        
        // First check for overdue urgent tasks
        if let overdueUrgent = activeTasks.first(where: { $0.isOverdue && $0.priority == MFCTaskPriority.urgent }) {
            return overdueUrgent
        }
        
        // Then any overdue tasks
        if let overdue = activeTasks.first(where: { $0.isOverdue }) {
            return overdue
        }
        
        // Then urgent tasks
        if let urgent = activeTasks.first(where: { $0.priority == MFCTaskPriority.urgent }) {
            return urgent
        }
        
        // Finally, next task by due date
        return activeTasks
            .filter { $0.dueDate != nil }
            .sorted { (task1, task2) in
                guard let date1 = task1.dueDate, let date2 = task2.dueDate else {
                    return task1.dueDate != nil
                }
                return date1 < date2
            }
            .first
    }
    
    private func formatShortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        
        if Calendar.current.isDate(date, inSameDayAs: Date()) {
            return "Today"
        } else if Calendar.current.isDate(date, inSameDayAs: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()) {
            return "Tomorrow"
        } else if Calendar.current.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) {
            formatter.dateFormat = "EEE"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }
}

// MARK: - Task Count Badge
struct TaskCountBadge: View {
    let count: Int
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(label)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Priority Badge
struct PriorityBadge: View {
    let priority: MFCTaskPriority
    
    var body: some View {
        Text(priority.displayName.uppercased())
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(priorityColor)
            .cornerRadius(4)
    }
    
    private var priorityColor: Color {
        switch priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case MFCTaskPriority.urgent:
            return .red
        }
    }
}

// MARK: - Create Task Sheet
struct CreateTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManager.shared
    @StateObject private var projectManager = ProjectManager.shared
    
    @State private var title = ""
    @State private var description = ""
    @State private var selectedCategory: TaskCategory?
    @State private var selectedProject: Project?
    @State private var priority: MFCTaskPriority = .medium
    @State private var dueDate = Date().addingTimeInterval(86400) // Tomorrow
    @State private var estimatedHours: Double = 1.0
    @State private var location = ""
    @State private var hasDueDate = true
    
    @State private var isCreating = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Basic Info
                    basicInfoSection
                    
                    // Project and Category
                    projectCategorySection
                    
                    // Details
                    detailsSection
                    
                    // Due Date and Time
                    dueDateSection
                    
                    Spacer(minLength: 100)
                }
                .padding(20)
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create") {
                        Task {
                            await createTask()
                        }
                    }
                    .disabled(title.isEmpty || isCreating)
                }
            }
            .alert("Error", isPresented: .constant(errorMessage != nil)) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .onAppear {
            Task {
                await loadData()
            }
        }
    }
    
    // MARK: - Sections
    
    private var basicInfoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Task Information")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Title")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                TextField("Enter task title", text: $title)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Description")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                TextField("Enter task description (optional)", text: $description, axis: .vertical)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .lineLimit(3...6)
            }
        }
    }
    
    private var projectCategorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Organization")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Project")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Menu {
                    Button("No Project") {
                        selectedProject = nil
                    }
                    
                    ForEach(projectManager.projects.filter { $0.isActive }, id: \.id) { project in
                        Button(project.name) {
                            selectedProject = project
                        }
                    }
                } label: {
                    HStack {
                        Text(selectedProject?.name ?? "Select Project")
                            .foregroundColor(selectedProject == nil ? .secondary : .primary)
                        
                        Spacer()
                        
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                }
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Category")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Menu {
                    Button("No Category") {
                        selectedCategory = nil
                    }
                    
                    ForEach(taskManager.taskCategories, id: \.id) { category in
                        Button(category.name) {
                            selectedCategory = category
                        }
                    }
                } label: {
                    HStack {
                        if let category = selectedCategory {
                            Image(systemName: category.icon)
                                .foregroundColor(Color(category.color))
                            
                            Text(category.name)
                                .foregroundColor(.primary)
                        } else {
                            Text("Select Category")
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                }
            }
        }
    }
    
    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Details")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Priority")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Picker("Priority", selection: $priority) {
                                                ForEach(MFCTaskPriority.allCases, id: \.self) { priority in
                        Text(priority.displayName)
                            .tag(priority)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Location")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                TextField("Location on site (optional)", text: $location)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Estimated Hours")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                HStack {
                    Slider(value: $estimatedHours, in: 0.5...24, step: 0.5)
                    
                    Text("\(estimatedHours, specifier: "%.1f")h")
                        .frame(width: 50, alignment: .trailing)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private var dueDateSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Schedule")
                .font(.headline)
                .fontWeight(.semibold)
            
            Toggle("Set Due Date", isOn: $hasDueDate)
                .font(.subheadline)
                .fontWeight(.medium)
            
            if hasDueDate {
                DatePicker("Due Date", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                    .font(.subheadline)
            }
        }
    }
    
    // MARK: - Actions
    
    private func loadData() async {
        await taskManager.loadTaskCategories()
        await projectManager.loadProjects()
    }
    
    private func createTask() async {
        isCreating = true
        errorMessage = nil
        
        let success = await taskManager.createTask(
            title: title,
            description: description.isEmpty ? nil : description,
            categoryId: selectedCategory?.id,
            projectId: selectedProject?.id,
            priority: priority,
            assignedTo: nil, // Can be assigned later
            dueDate: hasDueDate ? dueDate : nil,
            estimatedHours: estimatedHours,
            location: location.isEmpty ? nil : location,
            safetyRequirements: nil,
            materialsNeeded: nil,
            dependencies: nil
        )
        
        if success {
            dismiss()
        } else {
            errorMessage = taskManager.errorMessage
        }
        
        isCreating = false
    }
}

// MARK: - Preview
struct TaskManagementWidget_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            TaskManagementWidget(onTaskWidgetTap: {
                print("Task widget tapped")
            })
            
            // Show different states
            TaskManagementWidget(onTaskWidgetTap: {})
                .previewDisplayName("With Tasks")
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
} 