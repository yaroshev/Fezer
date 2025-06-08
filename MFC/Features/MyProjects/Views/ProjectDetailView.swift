import SwiftUI

struct ProjectDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var taskManager = ProjectTaskManager.shared
    @StateObject private var drawingManager = ProjectDrawingManager()
    
    let project: Project
    
    @State private var isEditing = false
    @State private var name: String
    @State private var description: String
    @State private var location: String
    @State private var assignedManager: User?
    @State private var availableManagers: [User] = []
    @State private var isActive: Bool
    @State private var isSaving = false
    @State private var showingDeleteAlert = false
    @State private var selectedTab: ProjectTab = .overview
    @State private var isLoadingManagers = false
    
    @StateObject private var userManager = UserManagementService.shared
    
    init(project: Project) {
        self.project = project
        self._name = State(initialValue: project.name)
        self._description = State(initialValue: project.description ?? "")
        self._location = State(initialValue: project.location ?? "")
        self._isActive = State(initialValue: project.isActive)
        // assignedManager will be loaded in onAppear
    }
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var hasChanges: Bool {
        name != project.name ||
        description != (project.description ?? "") ||
        location != (project.location ?? "") ||
        assignedManager?.id != project.assignedManagerId ||
        isActive != project.isActive
    }
    
    var body: some View {
            VStack(spacing: 0) {
                // Tab Selection (admin only)
                if !isEditing && taskManager.canViewTasks {
                    tabSelectionView
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
                
                // Content based on selected tab
                ScrollView {
                    VStack(spacing: 16) {
                        if isEditing {
                            editingForm
                        } else {
                            switch selectedTab {
                            case .overview:
                                detailView
                            case .technicalDrawings:
                                technicalDrawingsView
                            case .taskPhotos:
                                taskPhotosView
                            case .activeTasks:
                                activeTasksView
                            case .completedTasks:
                                completedTasksView
                            case .assignedTeams:
                                assignedTeamsView
                            }
                        }
                        
                        Spacer(minLength: 20)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .navigationTitle(isEditing ? "Edit Project" : "Project Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if isEditing {
                        Button("Cancel") {
                            cancelEditing()
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isEditing {
                        Button {
                            Task {
                                await saveChanges()
                            }
                        } label: {
                            if isSaving {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Text("Save")
                                    .fontWeight(.semibold)
                            }
                        }
                        .disabled(!isFormValid || !hasChanges || isSaving)
                    } else {
                        Menu {
                            Button {
                                isEditing = true
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            
                            Button {
                                Task {
                                    await projectManager.toggleProjectStatus(id: project.id)
                                }
                            } label: {
                                Label(
                                    project.isActive ? "Deactivate" : "Activate",
                                    systemImage: project.isActive ? "pause.circle" : "play.circle"
                                )
                            }
                            
                            Divider()
                            
                            Button(role: .destructive) {
                                showingDeleteAlert = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .alert("Delete Project", isPresented: $showingDeleteAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    Task {
                        let success = await projectManager.deleteProject(id: project.id)
                        if success {
                            dismiss()
                        }
                    }
                }
            } message: {
                Text("Are you sure you want to delete this project? This action cannot be undone.")
            }
            .alert("Error", isPresented: $projectManager.showingError) {
                Button("OK") {
                    projectManager.clearError()
                }
            } message: {
                Text(projectManager.errorMessage ?? "An error occurred")
            }
            .alert("Task Management Error", isPresented: $taskManager.showingError) {
                Button("OK") {
                    taskManager.clearError()
                }
            } message: {
                Text(taskManager.errorMessage ?? "An error occurred")
            }
            .sheet(isPresented: $taskManager.showingTaskPhotoUpload) {
                TaskPhotoUploadView(projectId: project.id)
            }
            .sheet(item: $taskManager.showingTaskDetail) { task in
                TaskDetailView(task: task, project: project)
            }
            .sheet(isPresented: $drawingManager.showingDrawingUpload) {
                DrawingUploadView(projectId: project.id, projectName: project.name)
            }
            .sheet(isPresented: $drawingManager.showingDrawingDetail, content: {
                if let drawing = drawingManager.selectedDrawing {
                    DrawingDetailView(drawing: drawing)
                }
            })
                    .task {
            if taskManager.canViewTasks {
                await taskManager.refreshData(for: project.id)
            }
            await loadManagersAndCurrentManager()
            await TeamManager.shared.loadProjectTeams(for: project.id)
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            Text(project.name)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Spacer()
            
            Circle()
                .fill(project.isActive ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
    
    // MARK: - Detail View
    private var detailView: some View {
        VStack(spacing: 12) {
            if let location = project.location {
                DetailRow(
                    title: "Location",
                    value: location,
                    icon: "location"
                )
            }
            
            if let description = project.description {
                DetailRow(
                    title: "Description",
                    value: description,
                    icon: "text.alignleft"
                )
            }
            
            if let managerName = project.managerName {
                DetailRow(
                    title: "Manager",
                    value: managerName,
                    icon: "person.badge.key"
                )
            }
            
            DetailRow(
                title: "Created",
                value: project.formattedCreatedDate,
                icon: "calendar"
            )
        }
    }
    
    // MARK: - Editing Form
    private var editingForm: some View {
        VStack(spacing: 20) {
            // Project Name
            VStack(alignment: .leading, spacing: 8) {
                Label("Project Name", systemImage: "building.2")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter project name", text: $name)
                    .textFieldStyle(CustomTextFieldStyle())
                    .autocapitalization(.words)
            }
            
            // Location
            VStack(alignment: .leading, spacing: 8) {
                Label("Location", systemImage: "location")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter location (optional)", text: $location)
                    .textFieldStyle(CustomTextFieldStyle())
                    .autocapitalization(.words)
            }
            
            // Description
            VStack(alignment: .leading, spacing: 8) {
                Label("Description", systemImage: "text.alignleft")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter description (optional)", text: $description, axis: .vertical)
                    .textFieldStyle(CustomTextFieldStyle())
                    .lineLimit(3...6)
                    .autocapitalization(.sentences)
            }
            
            // Assigned Manager
            VStack(alignment: .leading, spacing: 8) {
                Label("Project Manager", systemImage: "person.badge.key")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if isLoadingManagers {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Loading managers...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                } else {
                    Menu {
                        Button("No Manager Assigned") {
                            assignedManager = nil
                        }
                        
                        ForEach(availableManagers) { manager in
                            Button(manager.displayName) {
                                assignedManager = manager
                            }
                        }
                    } label: {
                        HStack {
                            if let manager = assignedManager {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color.blue)
                                        .frame(width: 24, height: 24)
                                        .overlay(
                                            Text(String(manager.displayName.prefix(1)))
                                                .font(.caption)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.white)
                                        )
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(manager.displayName)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)
                                        
                                        Text(manager.role.displayName)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            } else {
                                Text("Select manager (optional)")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                }
            }
            
            // Status Toggle
            VStack(alignment: .leading, spacing: 8) {
                Label("Status", systemImage: "power")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Toggle("Active Project", isOn: $isActive)
                    .toggleStyle(SwitchToggleStyle(tint: .blue))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
            }
        }
    }
    
    // MARK: - Actions
    private func cancelEditing() {
        name = project.name
        description = project.description ?? ""
        location = project.location ?? ""
        // Reset assigned manager to current project manager
        if let managerId = project.assignedManagerId {
            assignedManager = availableManagers.first { $0.id == managerId }
        } else {
            assignedManager = nil
        }
        isActive = project.isActive
        isEditing = false
    }
    
    private func saveChanges() async {
        isSaving = true
        
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        var updatedProject = project
        updatedProject.name = trimmedName
        updatedProject.location = trimmedLocation.isEmpty ? nil : trimmedLocation
        updatedProject.description = trimmedDescription.isEmpty ? nil : trimmedDescription
        updatedProject.assignedManagerId = assignedManager?.id
        updatedProject.isActive = isActive
        
        let success = await projectManager.updateProject(updatedProject)
        
        isSaving = false
        
        if success {
            isEditing = false
        }
    }
    
    // MARK: - Load Managers
    private func loadManagersAndCurrentManager() async {
        isLoadingManagers = true
        
        do {
            let allUsers = try await userManager.fetchAllUsers()
            // Filter for admins and employees who could be managers
            availableManagers = allUsers.filter { user in
                user.role == .admin || user.role == .employee
            }
            
            // Set current assigned manager if exists
            if let managerId = project.assignedManagerId {
                assignedManager = availableManagers.first { $0.id == managerId }
            }
        } catch {
            print("Failed to load managers: \(error)")
            availableManagers = []
        }
        
        isLoadingManagers = false
    }
}

// MARK: - Detail Row
struct DetailRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundColor(.primary)
            
            Text(value)
                .font(.body)
                .foregroundColor(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .cornerRadius(12)
        }
    }
}

// MARK: - Project Tab Enum
enum ProjectTab: String, CaseIterable {
    case overview = "Overview"
    case technicalDrawings = "Drawings"
    case taskPhotos = "Task Photos"
    case activeTasks = "Active Tasks"
    case completedTasks = "Completed"
    case assignedTeams = "Teams"
}

// MARK: - Tab Selection View
extension ProjectDetailView {
    private var tabSelectionView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(ProjectTab.allCases, id: \.self) { tab in
                    TabButton(
                        title: tab.rawValue,
                        count: getTabCount(for: tab),
                        isSelected: selectedTab == tab,
                        onTap: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedTab = tab
                            }
                        }
                    )
                }
            }
            .padding(.horizontal, 20)
        }
    }
    
    private func getTabCount(for tab: ProjectTab) -> Int? {
        switch tab {
        case .overview:
            return nil
        case .technicalDrawings:
            return 0 // TODO: Implement technical drawings count
        case .taskPhotos:
            return taskManager.taskPhotos.count
        case .activeTasks:
            return taskManager.activeTasks.count
        case .completedTasks:
            return taskManager.completedTasks.count
        case .assignedTeams:
            return TeamManager.shared.getProjectTeams(for: project.id).count
        }
    }
}

// MARK: - Technical Drawings View
extension ProjectDetailView {
    private var technicalDrawingsView: some View {
        VStack(spacing: 20) {
            // Header with add button (admin only)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Technical Drawings")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Project blueprints and technical documentation")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if taskManager.canManageTasks {
                    Button {
                        drawingManager.showingDrawingUpload = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            // Technical Drawings Grid
            if drawingManager.drawings.isEmpty {
                EmptyDrawingsView(canAdd: taskManager.canManageTasks) {
                    drawingManager.showingDrawingUpload = true
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                    ForEach(drawingManager.drawings) { drawing in
                        DrawingCard(
                            drawing: drawing,
                            onTap: {
                                drawingManager.selectedDrawing = drawing
                                drawingManager.showingDrawingDetail = true
                            },
                            onDelete: taskManager.canManageTasks ? {
                                Task {
                                    await drawingManager.deleteDrawing(id: drawing.id)
                                }
                            } : nil
                        )
                    }
                }
            }
        }
        .task {
            await drawingManager.loadDrawings(for: project.id)
        }
        .refreshable {
            await drawingManager.refreshDrawings(for: project.id)
        }
    }
}

// MARK: - Feature Row
struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundColor(.blue)
                .frame(width: 20)
            
            Text(text)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
        }
    }
}

// MARK: - Task Photos View
extension ProjectDetailView {
    private var taskPhotosView: some View {
        VStack(spacing: 20) {
            // Header with add button (admin only)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Task Photos")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Reference photos for creating tasks")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if taskManager.canManageTasks {
                    Button {
                        taskManager.showingTaskPhotoUpload = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            // Task Photos Grid
            if taskManager.taskPhotos.isEmpty {
                EmptyTaskPhotosView(canAdd: taskManager.canManageTasks) {
                    taskManager.showingTaskPhotoUpload = true
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                    ForEach(taskManager.taskPhotos) { photo in
                        TaskPhotoCard(
                            photo: photo,
                            taskCount: taskManager.getTasks(for: photo.id).count,
                            onTap: {
                                taskManager.selectedPhoto = photo
                            },
                            onDelete: taskManager.canManageTasks ? {
                                Task {
                                    await taskManager.deleteTaskPhoto(photo)
                                }
                            } : nil
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Active Tasks View
extension ProjectDetailView {
    private var activeTasksView: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Active Tasks")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("\(taskManager.activeTasks.count) tasks in progress")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Task statistics
                if let stats = taskManager.taskStatistics {
                    TaskStatsView(statistics: stats)
                }
            }
            
            // Tasks List
            if taskManager.activeTasks.isEmpty {
                EmptyTasksView(
                    title: "No Active Tasks",
                    subtitle: "All tasks are completed or create new tasks from photos",
                    systemImage: "checkmark.circle"
                )
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(taskManager.activeTasks) { task in
                        TaskCard(
                            task: task,
                            project: project,
                            onTap: {
                                taskManager.showingTaskDetail = task
                            }
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Completed Tasks View
extension ProjectDetailView {
    private var completedTasksView: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Completed Tasks")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("\(taskManager.completedTasks.count) tasks completed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            // Completed Tasks List
            if taskManager.completedTasks.isEmpty {
                EmptyTasksView(
                    title: "No Completed Tasks",
                    subtitle: "Completed tasks will appear here",
                    systemImage: "checkmark.circle.fill"
                )
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(taskManager.completedTasks) { task in
                        TaskCard(
                            task: task,
                            project: project,
                            onTap: {
                                taskManager.showingTaskDetail = task
                            }
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Assigned Teams View
extension ProjectDetailView {
    private var assignedTeamsView: some View {
        VStack(spacing: 20) {
            // Header with add button (admin only)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Assigned Teams")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    let teamCount = TeamManager.shared.getProjectTeams(for: project.id).count
                    Text("\(teamCount) team\(teamCount == 1 ? "" : "s") assigned")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if taskManager.canManageTasks {
                    Button {
                        // TODO: Implement team assignment
                        print("Team assignment - Coming soon")
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.green)
                    }
                }
            }
            
            // Teams List
            let projectTeams = TeamManager.shared.getProjectTeams(for: project.id)
            
            if projectTeams.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.3")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)
                    
                    Text("No Teams Assigned")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Text("Assign teams to this project to organize work and track progress. Teams help coordinate tasks and improve collaboration.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    if taskManager.canManageTasks {
                        Button {
                            // TODO: Implement team assignment
                            print("Team assignment - Coming soon")
                        } label: {
                            HStack {
                                Image(systemName: "person.3.fill")
                                    .font(.title3)
                                Text("Assign First Team")
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.green)
                            .cornerRadius(12)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(.vertical, 40)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(projectTeams) { assignment in
                        ProjectTeamCard(
                            assignment: assignment,
                            onRemove: taskManager.canManageTasks ? {
                                Task {
                                    await TeamManager.shared.removeTeamFromProject(
                                        teamId: assignment.teamId,
                                        projectId: project.id
                                    )
                                }
                            } : nil
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Project Team Card
struct ProjectTeamCard: View {
    let assignment: ProjectTeamAssignment
    let onRemove: (() -> Void)?
    
    @State private var showingRemoveAlert = false
    
    var body: some View {
        HStack(spacing: 12) {
            // Team icon
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.green)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "person.3")
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .medium))
                )
            
            // Team info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(assignment.teamName ?? "Unknown Team")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text("Team")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green)
                        .cornerRadius(3)
                }
                
                HStack(spacing: 8) {
                    Text("Assigned \(assignment.assignedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if let assignedByName = assignment.assignedByName {
                        Text("by \(assignedByName)")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            Spacer()
            
            // Remove button
            if let onRemove = onRemove {
                Button {
                    showingRemoveAlert = true
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.red)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
        .alert("Remove Team", isPresented: $showingRemoveAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Remove", role: .destructive) {
                onRemove?()
            }
        } message: {
            Text("Are you sure you want to remove this team from the project?")
        }
    }
}

#Preview {
    ProjectDetailView(
        project: Project(
            name: "3200 Tillicum",
            description: "Main office building renovation project with multiple phases",
            location: "Victoria, BC",
            isActive: true
        )
    )
} 