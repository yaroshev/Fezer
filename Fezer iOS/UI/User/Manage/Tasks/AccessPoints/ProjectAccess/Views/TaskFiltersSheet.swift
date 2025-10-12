import SwiftUI

// MARK: - Task Filters Sheet
struct TaskFiltersSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManagerService.shared
    @StateObject private var projectManager = ProjectManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Current Filters Summary
                    if hasActiveFilters {
                        currentFiltersSection
                    }
                    
                    // Project Filter
                    projectFilterSection
                    
                    // Category Filter
                    categoryFilterSection
                    
                    // Status Filter
                    statusFilterSection
                    
                    // Priority Filter
                    priorityFilterSection
                    
                    // Options
                    optionsSection
                    
                    Spacer(minLength: 100)
                }
                .padding(20)
            }
            .navigationTitle("Filter Tasks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if hasActiveFilters {
                        Button("Clear All") {
                            clearAllFilters()
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            .onAppear {
                Task {
                    await loadData()
                }
            }
        }
    }
    
    // MARK: - Current Filters Section
    
    private var currentFiltersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Active Filters")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 8) {
                if let selectedProject = taskManager.selectedProject,
                   let project = projectManager.projects.first(where: { $0.id == selectedProject }) {
                    FilterChip(
                        title: "Project: \(project.name)",
                        color: .blue,
                        onRemove: {
                            taskManager.selectedProject = nil
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
                
                if let selectedCategory = taskManager.selectedCategory,
                   let category = taskManager.taskCategories.first(where: { $0.id == selectedCategory }) {
                    FilterChip(
                        title: "Category: \(category.name)",
                        color: Color(category.color),
                        onRemove: {
                            taskManager.selectedCategory = nil
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
                
                if let selectedStatus = taskManager.selectedStatus {
                    FilterChip(
                        title: "Status: \(selectedStatus.displayName)",
                        color: taskManager.getStatusColor(for: selectedStatus),
                        onRemove: {
                            taskManager.selectedStatus = nil
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
                
                if let selectedPriority = taskManager.selectedPriority {
                    FilterChip(
                        title: "Priority: \(selectedPriority.displayName)",
                        color: taskManager.getPriorityColor(for: selectedPriority),
                        onRemove: {
                            taskManager.selectedPriority = nil
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
                
                if taskManager.includeCompleted {
                    FilterChip(
                        title: "Including Completed",
                        color: .green,
                        onRemove: {
                            taskManager.includeCompleted = false
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
                
                if taskManager.showOnlyMyTasks {
                    FilterChip(
                        title: "Only My Tasks",
                        color: .purple,
                        onRemove: {
                            taskManager.showOnlyMyTasks = false
                            Task { await taskManager.applyFilters() }
                        }
                    )
                }
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Project Filter Section
    
    private var projectFilterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Project")
                .font(.headline)
                .fontWeight(.semibold)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    // All Projects option
                    FilterOptionButton(
                        title: "All Projects",
                        isSelected: taskManager.selectedProject == nil,
                        color: .gray
                    ) {
                        taskManager.selectedProject = nil
                        Task { await taskManager.applyFilters() }
                    }
                    
                    // Individual projects
                    ForEach(projectManager.projects.filter { $0.isActive }, id: \.id) { project in
                        FilterOptionButton(
                            title: project.name,
                            isSelected: taskManager.selectedProject == project.id,
                            color: .blue
                        ) {
                            taskManager.selectedProject = taskManager.selectedProject == project.id ? nil : project.id
                            Task { await taskManager.applyFilters() }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }
    
    // MARK: - Category Filter Section
    
    private var categoryFilterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Category")
                .font(.headline)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                // All Categories option
                FilterOptionButton(
                    title: "All Categories",
                    isSelected: taskManager.selectedCategory == nil,
                    color: .gray
                ) {
                    taskManager.selectedCategory = nil
                    Task { await taskManager.applyFilters() }
                }
                
                // Individual categories
                ForEach(taskManager.taskCategories, id: \.id) { category in
                    FilterOptionButton(
                        title: category.name,
                        isSelected: taskManager.selectedCategory == category.id,
                        color: Color(category.color),
                        icon: category.icon
                    ) {
                        taskManager.selectedCategory = taskManager.selectedCategory == category.id ? nil : category.id
                        Task { await taskManager.applyFilters() }
                    }
                }
            }
        }
    }
    
    // MARK: - Status Filter Section
    
    private var statusFilterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Status")
                .font(.headline)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                // All Statuses option
                FilterOptionButton(
                    title: "All Statuses",
                    isSelected: taskManager.selectedStatus == nil,
                    color: .gray
                ) {
                    taskManager.selectedStatus = nil
                    Task { await taskManager.applyFilters() }
                }
                
                // Individual statuses
                ForEach(FezerTaskStatus.allCases, id: \.self) { status in
                    FilterOptionButton(
                        title: status.displayName,
                        isSelected: taskManager.selectedStatus == status,
                        color: taskManager.getStatusColor(for: status),
                        icon: status.icon
                    ) {
                        taskManager.selectedStatus = taskManager.selectedStatus == status ? nil : status
                        Task { await taskManager.applyFilters() }
                    }
                }
            }
        }
    }
    
    // MARK: - Priority Filter Section
    
    private var priorityFilterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Priority")
                .font(.headline)
                .fontWeight(.semibold)
            
            HStack(spacing: 12) {
                // All Priorities option
                FilterOptionButton(
                    title: "All",
                    isSelected: taskManager.selectedPriority == nil,
                    color: .gray
                ) {
                    taskManager.selectedPriority = nil
                    Task { await taskManager.applyFilters() }
                }
                
                // Individual priorities
                                        ForEach(FezerTaskPriority.allCases, id: \.self) { priority in
                    FilterOptionButton(
                        title: priority.displayName,
                        isSelected: taskManager.selectedPriority == priority,
                        color: taskManager.getPriorityColor(for: priority)
                    ) {
                        taskManager.selectedPriority = taskManager.selectedPriority == priority ? nil : priority
                        Task { await taskManager.applyFilters() }
                    }
                }
            }
        }
    }
    
    // MARK: - Options Section
    
    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Options")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 16) {
                // Include Completed Toggle
                Toggle(isOn: Binding(
                    get: { taskManager.includeCompleted },
                    set: { newValue in
                        taskManager.includeCompleted = newValue
                        Task { await taskManager.applyFilters() }
                    }
                )) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundColor(.green)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Include Completed Tasks")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Text("Show completed tasks in the list")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .tint(.green)
                
                // Show Only My Tasks Toggle
                Toggle(isOn: Binding(
                    get: { taskManager.showOnlyMyTasks },
                    set: { newValue in
                        taskManager.showOnlyMyTasks = newValue
                        Task { await taskManager.applyFilters() }
                    }
                )) {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .font(.title3)
                            .foregroundColor(.purple)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Only My Tasks")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Text("Show only tasks assigned to me")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .tint(.purple)
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
    }
    
    // MARK: - Computed Properties
    
    private var hasActiveFilters: Bool {
        taskManager.selectedProject != nil ||
        taskManager.selectedCategory != nil ||
        taskManager.selectedStatus != nil ||
        taskManager.selectedPriority != nil ||
        taskManager.includeCompleted ||
        taskManager.showOnlyMyTasks
    }
    
    // MARK: - Helper Methods
    
    private func clearAllFilters() {
        taskManager.clearFilters()
    }
    
    private func loadData() async {
        await taskManager.loadTaskCategories()
        await projectManager.loadProjects()
    }
}

// MARK: - Filter Option Button
struct FilterOptionButton: View {
    let title: String
    let isSelected: Bool
    let color: Color
    let icon: String?
    let action: () -> Void
    
    init(title: String, isSelected: Bool, color: Color, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.color = color
        self.icon = icon
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.caption)
                        .foregroundColor(isSelected ? .white : color)
                }
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? color : Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(color, lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Filter Chip
struct FilterChip: View {
    let title: String
    let color: Color
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.white)
            
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color)
        .cornerRadius(12)
    }
}

// MARK: - Preview
struct TaskFiltersSheet_Previews: PreviewProvider {
    static var previews: some View {
        TaskFiltersSheet()
    }
} 