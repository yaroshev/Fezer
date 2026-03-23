import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import UIKit

// MARK: - Home Access: Create Task Sheet Component
/// Task creation functionality for the home access point
/// Contains ONLY task creation code
struct CreateTaskSheet: View {
    var blueprint: Blueprint? = nil
    var pinLocation: CGPoint? = nil
    var project: Project? = nil
    var locationId: UUID? = nil
    var onDismiss: (() -> Void)? = nil
    var onTaskCreated: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel: CreateTaskViewModel
    
    init(
        blueprint: Blueprint? = nil,
        pinLocation: CGPoint? = nil,
        project: Project? = nil,
        locationId: UUID? = nil,
        onDismiss: (() -> Void)? = nil,
        onTaskCreated: (() -> Void)? = nil
    ) {
        self.blueprint = blueprint
        self.pinLocation = pinLocation
        self.project = project
        self.locationId = locationId
        self.onDismiss = onDismiss
        self.onTaskCreated = onTaskCreated

        let vm = CreateTaskViewModel()
        vm.blueprint = blueprint
        vm.pinLocation = pinLocation
        vm.project = project
        if let project = project {
            vm.selectedProjectId = project.id
        }
        if let locationId = locationId {
            vm.selectedLocationId = locationId
        }
        _viewModel = StateObject(wrappedValue: vm)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Pin location UI intentionally hidden
                    // Task Details
                    taskDetailsCard
                        .padding(.horizontal)
                    // Delegation
                    taskDelegationCard
                        .padding(.horizontal)
                    // Timing
                    timingCard
                        .padding(.horizontal)
                    // Error Section
                    if let errorMessage = viewModel.errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red)
                            Text(errorMessage)
                                .font(.callout)
                                .foregroundColor(.red)
                        }
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal)
                    }
                }
                .padding(.top, 8)
                .background(Color(.systemGroupedBackground))
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.red)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { Task { await viewModel.createTask() } }) {
                        if viewModel.isSaving {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text("Create")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(viewModel.isSaving || viewModel.title.isEmpty)
                    .accessibilityIdentifier("createTaskButton")
                }
            }
            .onAppear {
                viewModel.startDate = Date()
                Task { await viewModel.loadUsersAndTeams() }
                if let pid = viewModel.selectedProjectId {
                    Task { await viewModel.loadLocationsForProject(pid) }
                }
            }
            .onChange(of: viewModel.selectedProjectId) { _, newValue in
                viewModel.selectedLocationId = nil
                if let pid = newValue {
                    Task { await viewModel.loadLocationsForProject(pid) }
                } else {
                    viewModel.availableLocations = []
                    viewModel.locationNodes = []
                }
            }
            .onChange(of: viewModel.selectedMediaItems) { _ in
                Task {
                    await viewModel.processSelectedMediaItems()
                }
            }
            .fileImporter(
                isPresented: $viewModel.showBlueprintPicker,
                allowedContentTypes: viewModel.allowedFileTypes,
                allowsMultipleSelection: true
            ) { result in
                viewModel.handleFileImportResult(result)
            }
            // Instant team creation handled inline; no create team sheet
            .alert("Task Created", isPresented: $viewModel.showSuccessMessage) {
                Button("OK") {
                    if let onTaskCreated = onTaskCreated { onTaskCreated() }
                    if let onDismiss = onDismiss {
                        onDismiss()
                    } else {
                        dismiss()
                    }
                }
            } message: {
                Text("Task has been created successfully!")
            }
        }
    }
    
    // MARK: - Card Views
    
    private var taskDetailsCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Title
                VStack(alignment: .leading, spacing: 8) {
                    Text("Title")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Task Title", text: $viewModel.title)
                        .accessibilityIdentifier("taskTitleField")
                        .font(.body)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                // Description
                VStack(alignment: .leading, spacing: 8) {
                    Text("Description")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Add task description...", text: $viewModel.description, axis: .vertical)
                        .accessibilityIdentifier("taskDescriptionField")
                        .font(.body)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .lineLimit(3...6)
                }
                // Attachments
                VStack(alignment: .leading, spacing: 12) {
                    Text("Attachments")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    
                    HStack(spacing: 12) {
                        PhotosPicker(
                            selection: $viewModel.selectedMediaItems,
                            maxSelectionCount: 10,
                            matching: .any(of: [.images, .videos])
                        ) {
                            HStack {
                                Image(systemName: "camera.fill")
                                Text("Photo/Video")
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .shadow(color: .blue.opacity(0.25), radius: 4, x: 0, y: 2)
                        }
                        
                        Button {
                            viewModel.showBlueprintPicker = true
                        } label: {
                            HStack {
                                Image(systemName: "doc.fill")
                                Text("Document")
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .foregroundColor(.blue)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.blue, lineWidth: 1)
                            )
                        }
                    }
                }
                
                if !viewModel.blueprintFiles.isEmpty {
                    attachedFilesList
                }
                
                if !viewModel.mediaFiles.isEmpty {
                    attachedMediaView
                }
            }
        }
    }

    // MARK: - Helpers
    private func instantCreateTeam() async {
        let companies = (try? await CompanySupabaseService.shared.fetchCompanies()) ?? []
        guard companies.count == 1, let companyId = companies.first?.id else { return }
        guard let team = await TeamManager.shared.createTeamInstant(companyId: companyId) else { return }
        await MainActor.run {
            if !viewModel.availableTeams.contains(where: { $0.id == team.id }) {
                viewModel.availableTeams.insert(team, at: 0)
            }
            viewModel.selectedTeam = team.id
        }
    }
    
    private var taskDelegationCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Project Selection
                VStack(alignment: .leading, spacing: 8) {
                    Text("Project")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    if ProjectManager.shared.projects.isEmpty {
                        ProgressView("Loading projects...")
                            .onAppear {
                                Task { await ProjectManager.shared.loadProjects() }
                            }
                    } else {
                        Picker("Select Project", selection: $viewModel.selectedProjectId) {
                            Text("Select a project").tag(UUID?.none)
                            ForEach(ProjectManager.shared.projects, id: \.id) { project in
                                Text("\(project.name) \(project.location.map { "- \($0)" } ?? "")").tag(Optional(project.id))
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                
                // Location Selection
                if viewModel.selectedProjectId != nil && !viewModel.availableLocations.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Location")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Menu {
                            Button {
                                viewModel.selectedLocationId = nil
                            } label: {
                                Label("None", systemImage: "minus.circle")
                            }
                            Divider()
                            ForEach(viewModel.flatLocationsWithDepth) { item in
                                Button {
                                    viewModel.selectedLocationId = item.location.id
                                } label: {
                                    Label(
                                        String(repeating: "  ", count: item.depth) + item.location.name,
                                        systemImage: item.location.locationTypeEnum.icon
                                    )
                                }
                            }
                        } label: {
                            HStack {
                                Image(systemName: "mappin.circle.fill")
                                    .foregroundStyle(viewModel.selectedLocationId != nil ? .green : .blue)
                                Text(viewModel.selectedLocationLabel ?? "Select Location")
                                    .foregroundStyle(viewModel.selectedLocationId == nil ? .secondary : .primary)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                
                // Team Selection
                VStack(alignment: .leading, spacing: 8) {
                    selectionField(
                        title: "Team",
                        icon: "person.3.fill",
                        placeholder: "Select Team",
                        selectedText: viewModel.selectedTeam.flatMap { id in
                            viewModel.availableTeams.first { $0.id == id }?.name
                        },
                        content: {
                            Picker("Assign to Team", selection: $viewModel.selectedTeam) {
                                Text("None").tag(UUID?.none)
                                ForEach(viewModel.availableTeams, id: \.id) { team in
                                    Text(team.name).tag(Optional(team.id))
                                }
                            }
                        }
                    )
                    
                    Button {
                        Task { await instantCreateTeam() }
                    } label: {
                        Label("Create New Team", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.blue)
                    }
                    .padding(.leading, 4)
                }
                
                // Individual Selection
                selectionField(
                    title: "Individual",
                    icon: "person.fill",
                    placeholder: "Select Individual",
                    selectedText: viewModel.selectedAssignee.flatMap { id in
                        viewModel.availableUsers.first { $0.id == id }?.displayName
                    },
                    content: {
                        Picker("Assign to User", selection: $viewModel.selectedAssignee) {
                            Text("None").tag(UUID?.none)
                            ForEach(viewModel.availableUsers, id: \.id) { user in
                                Text(user.displayName).tag(Optional(user.id))
                            }
                        }
                    }
                )

                if viewModel.selectedAssignee != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Assignee Permissions")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        VStack(spacing: 0) {
                            Toggle(isOn: $viewModel.assigneeCanEdit) {
                                Label("Can Edit", systemImage: "pencil")
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            Divider().padding(.leading, 40)
                            Toggle(isOn: $viewModel.assigneeCanComplete) {
                                Label("Can Complete", systemImage: "checkmark.circle")
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            Divider().padding(.leading, 40)
                            Toggle(isOn: $viewModel.assigneeCanLeave) {
                                Label("Can Leave", systemImage: "arrow.right.circle")
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                        }
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }

                // Inventory
                VStack(alignment: .leading, spacing: 12) {
                    Text("Required Inventory")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    
                    HStack(spacing: 12) {
                        Button {
                            // Tools selection to be implemented
                        } label: {
                            HStack {
                                Image(systemName: "wrench.and.screwdriver.fill")
                                Text("Add Tools")
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .shadow(color: .blue.opacity(0.25), radius: 4, x: 0, y: 2)
                        }
                        
                        Button {
                            // Supplies selection to be implemented
                        } label: {
                            HStack {
                                Image(systemName: "shippingbox.fill")
                                Text("Add Supplies")
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .foregroundColor(.blue)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.blue, lineWidth: 1)
                            )
                        }
                    }
                }
            }
        }
    }
    
    private var timingCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 28) {
                // Start (left) and Due (right) on one row
                VStack(alignment: .leading, spacing: 10) {
                    Text("Schedule")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Start")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            DatePicker("", selection: $viewModel.startDate, displayedComponents: [.date, .hourAndMinute])
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .tint(.blue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.tertiarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Due")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            DatePicker("", selection: $viewModel.dueDate, displayedComponents: [.date, .hourAndMinute])
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .tint(.blue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.tertiarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                // Estimated Duration
                VStack(alignment: .leading, spacing: 14) {
                    Text("Estimated Duration")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Days (8 hrs/day)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("0", value: $viewModel.estimatedDurationDays, formatter: NumberFormatter())
                                .keyboardType(.numberPad)
                                .frame(width: 60)
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hours")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("0", value: $viewModel.estimatedDurationHours, formatter: NumberFormatter())
                                .keyboardType(.numberPad)
                                .frame(width: 60)
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Minutes")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("0", value: $viewModel.estimatedDurationMinutes, formatter: NumberFormatter())
                                .keyboardType(.numberPad)
                                .frame(width: 60)
                                .textFieldStyle(.roundedBorder)
                        }
                        Spacer()
                    }
                    // Computed summary
                    let totalMinutes = viewModel.totalEstimatedMinutes
                    let totalHours = totalMinutes / 60
                    let remMinutes = totalMinutes % 60
                    Text("Total: \(totalHours) hours \(remMinutes) minutes")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
                // Priority
                VStack(alignment: .leading, spacing: 8) {
                    Text("Priority")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 0) {
                        ForEach(FezerTaskPriority.allCases, id: \.self) { priority in
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    viewModel.priority = priority
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(priority.priorityColor)
                                        .frame(width: 12, height: 12)
                                    Text(priority.displayName)
                                        .font(.system(size: 15, weight: .medium))
                                }
                                .foregroundColor(viewModel.priority == priority ? .white : .primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(viewModel.priority == priority ? Color.blue : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }
    
    // MARK: - Supporting Views
    
    private func CardView<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    
    private func selectionField<Content: View>(
        title: String,
        icon: String,
        placeholder: String,
        selectedText: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            
            Menu {
                content()
            } label: {
                HStack {
                    Image(systemName: icon)
                        .foregroundStyle(.blue)
                    Text(selectedText ?? placeholder)
                        .foregroundStyle(selectedText == nil ? .secondary : .primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
    
    private var attachedFilesList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(viewModel.blueprintFiles) { file in
                    HStack {
                    Label(file.name, systemImage: "doc.fill")
                            .font(.subheadline)
                        .lineLimit(1)
                    
                        Spacer()
                    
                    Button {
                            viewModel.removeBlueprint(file)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
    
    private var attachedMediaView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(viewModel.mediaFiles) { file in
                    if let uiImage = UIImage(data: file.data) {
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 100, height: 100)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Button {
                                viewModel.removeMediaFile(file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                        }
                    } else {
                        // Fallback for non-image media (e.g., video) – show generic icon
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(.tertiarySystemGroupedBackground))
                                .frame(width: 100, height: 100)
                                .overlay(
                                    Image(systemName: "video.fill")
                                        .font(.title)
                                        .foregroundStyle(.blue)
                                )
                            Button {
                                viewModel.removeMediaFile(file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Task Priority Extension
extension FezerTaskPriority {
    var icon: String {
        "circle.fill"
    }
    
    var priorityColor: Color {
        switch self {
        case .low: return .green
        case .medium: return .orange
        case .high: return .red
        case .urgent: return .purple
        case .extreme: return .red
        }
    }
}


#Preview {
    CreateTaskSheet()
} 
