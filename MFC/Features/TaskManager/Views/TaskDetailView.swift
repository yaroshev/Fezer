import SwiftUI

// MARK: - Task Detail View
struct TaskDetailView: View {
    let task: TaskDetailed
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManager.shared
    @StateObject private var taskService = TaskService.shared
    @StateObject private var authManager = AuthManager.shared
    
    @State private var taskUpdates: [MFCTaskUpdate] = []
    @State private var checklistItems: [TaskChecklistItem] = []
    @State private var showingEditSheet = false
    @State private var showingCompleteSheet = false
    @State private var showingCommentSheet = false
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    if isLoading {
                        loadingView
                    } else {
                        // Task Header
                        taskHeaderSection
                        
                        // Task Details
                        taskDetailsSection
                        
                        // Progress Section
                        if task.status == .active {
                            progressSection
                        }
                        
                        // Checklist Section
                        if !checklistItems.isEmpty {
                            checklistSection
                        }
                        
                        // Task Updates/Activity
                        taskUpdatesSection
                    }
                }
                .padding(20)
            }
            .navigationTitle("Task Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if canEditTask {
                        Menu {
                            Button("Edit Task") {
                                showingEditSheet = true
                            }
                            
                            if task.status != .completed && canCompleteTask {
                                Button("Mark Complete") {
                                    showingCompleteSheet = true
                                }
                            }
                            
                            Button("Add Comment") {
                                showingCommentSheet = true
                            }
                            
                            if canManageTask {
                                Button("Delete Task", role: .destructive) {
                                    Task {
                                        await deleteTask()
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.title3)
                        }
                    }
                }
            }
            .onAppear {
                Task {
                    await loadTaskData()
                }
            }
            .refreshable {
                await loadTaskData()
            }
            .sheet(isPresented: $showingEditSheet) {
                EditTaskSheet(task: task)
            }
            .sheet(isPresented: $showingCompleteSheet) {
                CompleteTaskSheet(task: task)
            }
            .sheet(isPresented: $showingCommentSheet) {
                AddCommentSheet(task: task) {
                    Task {
                        await loadTaskUpdates()
                    }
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
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.orange)
            
            Text("Loading task details...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
    
    // MARK: - Task Header Section
    
    private var taskHeaderSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Title and Status
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(task.title)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    if let description = task.description, !description.isEmpty {
                        Text(description)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Spacer()
                
                VStack(spacing: 8) {
                                            TaskStatusBadge(status: task.status)
                    PriorityBadge(priority: task.priority)
                }
            }
            
            // Category and Project
            HStack(spacing: 16) {
                if let categoryName = task.categoryName {
                    HStack(spacing: 6) {
                        if let categoryIcon = task.categoryIcon {
                            Image(systemName: categoryIcon)
                                .font(.caption)
                                .foregroundColor(categoryColor)
                        }
                        
                        Text(categoryName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(categoryColor.opacity(0.1))
                    .cornerRadius(6)
                }
                
                if let projectName = task.projectName {
                    HStack(spacing: 6) {
                        Image(systemName: "building.2")
                            .font(.caption)
                            .foregroundColor(.blue)
                        
                        Text(projectName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
                }
                
                Spacer()
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Task Details Section
    
    private var taskDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Details")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 12) {
                // Assignee
                if let assignedUserName = task.assignedUserDisplayName {
                    DetailRow(
                        icon: "person.circle",
                        title: "Assigned To",
                        value: assignedUserName,
                        color: .blue
                    )
                } else {
                    DetailRow(
                        icon: "person.circle",
                        title: "Assigned To",
                        value: "Unassigned",
                        color: .gray
                    )
                }
                
                // Creator
                DetailRow(
                    icon: "person.badge.plus",
                    title: "Created By",
                    value: task.creatorDisplayName,
                    color: .purple
                )
                
                // Due Date
                if let dueDate = task.dueDate {
                    DetailRow(
                        icon: "calendar",
                        title: "Due Date",
                        value: formatDate(dueDate),
                        color: task.isOverdue ? .red : .orange
                    )
                }
                
                // Location
                if let location = task.location, !location.isEmpty {
                    DetailRow(
                        icon: "location",
                        title: "Location",
                        value: location,
                        color: .green
                    )
                }
                
                // Estimated Hours
                if let estimatedHours = task.estimatedHours {
                    DetailRow(
                        icon: "clock",
                        title: "Estimated Time",
                        value: String(format: "%.1f hours", estimatedHours),
                        color: .indigo
                    )
                }
                
                // Created Date
                DetailRow(
                    icon: "calendar.badge.plus",
                    title: "Created",
                    value: formatDate(task.createdAt),
                    color: .gray
                )
                
                // Completed Date
                if let completedAt = task.completedAt {
                    DetailRow(
                        icon: "checkmark.circle",
                        title: "Completed",
                        value: formatDate(completedAt),
                        color: .green
                    )
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Progress Section
    
    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Progress")
                .font(.headline)
                .fontWeight(.semibold)
            
            if let estimatedHours = task.estimatedHours, estimatedHours > 0 {
                VStack(spacing: 8) {
                    HStack {
                        Text("Time Progress")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Spacer()
                        
                        Text(String(format: "%.1fh / %.1fh", task.actualHours ?? 0, estimatedHours))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    let progress = (task.actualHours ?? 0) / estimatedHours
                    ProgressView(value: min(progress, 1.0))
                        .tint(progress > 1.0 ? .red : .blue)
                }
            }
            
            // Quick Actions
            HStack(spacing: 12) {
                if task.assignedTo != authManager.currentUser?.id && canAssignToSelf {
                    Button("Assign to Me") {
                        Task {
                            await assignToMe()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
                
                if canCompleteTask && task.status != .completed {
                    Button("Mark Complete") {
                        showingCompleteSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                
                Spacer()
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Checklist Section
    
    private var checklistSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Checklist")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                let completedCount = checklistItems.filter { $0.isCompleted }.count
                Text("\(completedCount)/\(checklistItems.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            VStack(spacing: 8) {
                ForEach(checklistItems, id: \.id) { item in
                    ChecklistItemRow(
                        item: item,
                        onToggle: {
                            Task {
                                await toggleChecklistItem(item)
                            }
                        }
                    )
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Task Updates Section
    
    private var taskUpdatesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Activity")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("Add Comment") {
                    showingCommentSheet = true
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
            
            if taskUpdates.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.bubble")
                        .font(.title2)
                        .foregroundColor(.gray)
                    
                    Text("No activity yet")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                VStack(spacing: 12) {
                    ForEach(taskUpdates, id: \.id) { update in
                        TaskUpdateRow(update: update)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Computed Properties
    
    private var categoryColor: Color {
        if let categoryColor = task.categoryColor {
            return Color(categoryColor)
        }
        return .gray
    }
    
    private var canEditTask: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .admin || task.createdBy == currentUser.id || task.assignedTo == currentUser.id
    }
    
    private var canCompleteTask: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .admin || task.assignedTo == currentUser.id
    }
    
    private var canManageTask: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return currentUser.role == .admin || task.createdBy == currentUser.id
    }
    
    private var canAssignToSelf: Bool {
        guard let currentUser = authManager.currentUser else { return false }
        return task.assignedTo != currentUser.id && (currentUser.role == .admin || currentUser.role == .employee)
    }
    
    // MARK: - Helper Methods
    
    private func loadTaskData() async {
        isLoading = true
        
        async let updatesTask = loadTaskUpdates()
        async let checklistTask = loadChecklistItems()
        
        await updatesTask
        await checklistTask
        
        isLoading = false
    }
    
    private func loadTaskUpdates() async {
        do {
            taskUpdates = try await taskService.fetchTaskUpdates(for: task.id)
        } catch {
            errorMessage = "Failed to load task updates: \(error.localizedDescription)"
        }
    }
    
    private func loadChecklistItems() async {
        do {
            checklistItems = try await taskService.fetchChecklistItems(for: task.id)
        } catch {
            errorMessage = "Failed to load checklist items: \(error.localizedDescription)"
        }
    }
    
    private func toggleChecklistItem(_ item: TaskChecklistItem) async {
        guard let currentUser = authManager.currentUser else { return }
        
        do {
            let updatedItem = try await taskService.toggleChecklistItem(item, completedBy: currentUser.id)
            
            if let index = checklistItems.firstIndex(where: { $0.id == item.id }) {
                checklistItems[index] = updatedItem
            }
        } catch {
            errorMessage = "Failed to update checklist item: \(error.localizedDescription)"
        }
    }
    
    private func assignToMe() async {
        guard let currentUser = authManager.currentUser else { return }
        
        let success = await taskManager.assignTask(task, to: currentUser.id)
        
        if success {
            // Refresh task data
            await loadTaskData()
        } else {
            errorMessage = taskManager.errorMessage
        }
    }
    
    private func deleteTask() async {
        let success = await taskManager.deleteTask(task)
        
        if success {
            dismiss()
        } else {
            errorMessage = taskManager.errorMessage
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Supporting Views

struct TaskStatusBadge: View {
    let status: MFCTaskStatus
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.icon)
                .font(.caption)
            
            Text(status.displayName)
                .font(.caption)
                .fontWeight(.semibold)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(statusColor)
        .cornerRadius(8)
    }
    
    private var statusColor: Color {
        switch status {
        case .upcoming:
            return .gray
        case .active:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        case .cancelled:
            return .red
        }
    }
}

struct DetailRow: View {
    let icon: String
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 24, alignment: .center)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            
            Spacer()
        }
    }
}

struct ChecklistItemRow: View {
    let item: TaskChecklistItem
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(item.isCompleted ? .green : .gray)
                
                Text(item.itemText)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .strikethrough(item.isCompleted)
                    .opacity(item.isCompleted ? 0.6 : 1.0)
                
                Spacer()
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct TaskUpdateRow: View {
    let update: MFCTaskUpdate
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: update.updateType.icon)
                .font(.caption)
                .foregroundColor(.blue)
                .frame(width: 20, alignment: .center)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(update.updateType.displayName)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.blue)
                    
                    Spacer()
                    
                    Text(RelativeDateTimeFormatter().localizedString(for: update.createdAt, relativeTo: Date()))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                if let content = update.content, !content.isEmpty {
                    Text(content)
                        .font(.caption)
                        .foregroundColor(.primary)
                }
                
                if let hoursLogged = update.hoursLogged {
                    Text(String(format: "Logged %.1f hours", hoursLogged))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview
struct TaskDetailView_Previews: PreviewProvider {
    static var previews: some View {
        let sampleTask = TaskDetailed(
            id: UUID(),
            title: "Install Foundation Forms",
            description: "Set up forms for concrete foundation pour",
            categoryId: UUID(),
            projectId: UUID(),
            priority: .high,
                                    status: .active,
            assignedTo: UUID(),
            createdBy: UUID(),
            dueDate: Date().addingTimeInterval(86400),
            completedAt: nil,
            estimatedHours: 8.0,
            actualHours: 3.5,
            location: "North Wall Section",
            safetyRequirements: nil,
            materialsNeeded: nil,
            dependencies: nil,
            createdAt: Date().addingTimeInterval(-86400),
            updatedAt: nil,
            isActive: true,
            categoryName: "Foundation",
            categoryColor: "gray",
            categoryIcon: "building.2.fill",
            projectName: "Downtown Plaza",
            assignedFullName: "John Doe",
            creatorFullName: "Jane Smith"
        )
        
        TaskDetailView(task: sampleTask)
    }
} 