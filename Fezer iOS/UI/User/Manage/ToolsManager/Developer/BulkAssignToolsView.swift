import SwiftUI

// MARK: - Bulk Assign Tools View
struct BulkAssignToolsView: View {
    @StateObject private var toolService = ToolTrackingService.shared
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var toolsManager = ToolsManagerService.shared
    
    @State private var tools: [Tool] = []
    @State private var selectedToolIds: Set<UUID> = []
    @State private var selectedProject: Project?
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showingConfirmation = false
    @State private var searchText = ""
    
    var body: some View {
        VStack(spacing: 0) {
            // Header Section
            headerSection
            
            // Project Selection
            if !projectManager.projects.filter({ $0.isActive }).isEmpty {
                projectSelectionSection
            }
            
            // Content (stable ScrollView to prevent search bar jump)
            contentScrollView
            
            // Bottom Action Bar
            if !selectedToolIds.isEmpty && selectedProject != nil {
                bottomActionBar
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Assign Tools to Projects")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchText, prompt: "Search tools...")
        .onAppear {
            Task {
                await loadData()
            }
        }
        .alert("Confirm Assignment", isPresented: $showingConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Assign") {
                Task {
                    await assignToolsToProject()
                }
            }
        } message: {
            if let project = selectedProject {
                Text("Are you sure you want to assign \(selectedToolIds.count) tool\(selectedToolIds.count == 1 ? "" : "s") to \(project.name)?")
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Select Tools & Project")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Choose tools and assign them to a project")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if !tools.isEmpty {
                    Button(selectedToolIds.count == filteredTools.count ? "Deselect All" : "Select All") {
                        if selectedToolIds.count == filteredTools.count {
                            selectedToolIds.removeAll()
                        } else {
                            selectedToolIds = Set(filteredTools.map { $0.id })
                        }
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
            }
            
            // Selection Summary
            if !selectedToolIds.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    
                    Text("\(selectedToolIds.count) tool\(selectedToolIds.count == 1 ? "" : "s") selected")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var projectSelectionSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Target Project")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            Menu {
                Button("No Project") {
                    selectedProject = nil
                }
                
                Divider()
                
                ForEach(projectManager.projects.filter { $0.isActive }) { project in
                    Button {
                        selectedProject = project
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.name)
                            if let location = project.location {
                                Text(location)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "building.2")
                        .foregroundColor(.purple)
                        .font(.title2)
                        .frame(width: 32, height: 32)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(8)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Project")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(selectedProject?.name ?? "Select Project")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        if let location = selectedProject?.location {
                            Text(location)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading tools...")
                .foregroundColor(.secondary)
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "building.2.crop.circle")
                .font(.system(size: 60))
                .foregroundColor(.purple)
            
            Text("No Tools Available")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Add tools to your inventory to assign them to projects")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
    
    private var contentScrollView: some View {
        ZStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(filteredTools) { tool in
                        ToolAssignmentCard(
                            tool: tool,
                            isSelected: selectedToolIds.contains(tool.id)
                        ) {
                            toggleToolSelection(tool.id)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }

            if isLoading {
                loadingView
                    .padding(.top, 40)
            } else if tools.isEmpty {
                emptyStateView
                    .padding(.top, 40)
            }
        }
    }
    
    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            Button {
                showingConfirmation = true
            } label: {
                HStack {
                    if isSaving {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "building.2.crop.circle.fill")
                            .font(.title3)
                    }
                    
                    Text(isSaving ? "Assigning..." : "Assign \(selectedToolIds.count) Tool\(selectedToolIds.count == 1 ? "" : "s")")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.purple)
                .cornerRadius(16)
            }
            .disabled(isSaving)
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Computed Properties
    
    private var filteredTools: [Tool] {
        if searchText.isEmpty {
            return tools.sorted { $0.name < $1.name }
        } else {
            return tools.filter { tool in
                tool.name.localizedCaseInsensitiveContains(searchText) ||
                (tool.category?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                (tool.serialNumber?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                (tool.projectName?.localizedCaseInsensitiveContains(searchText) ?? false)
            }.sorted { $0.name < $1.name }
        }
    }
    
    // MARK: - Methods
    
    private func loadData() async {
        isLoading = true
        errorMessage = nil
        
        do {
            async let toolsTask = toolService.fetchTools()
            let _ = await projectManager.loadProjects()
            
            tools = try await toolsTask
        } catch {
            errorMessage = "Failed to load data: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    private func toggleToolSelection(_ toolId: UUID) {
        if selectedToolIds.contains(toolId) {
            selectedToolIds.remove(toolId)
        } else {
            selectedToolIds.insert(toolId)
        }
    }
    
    private func assignToolsToProject() async {
        guard let project = selectedProject else { return }
        
        isSaving = true
        errorMessage = nil
        
        do {
            // Create a copy of tools array for the operation
            var toolsCopy = tools
            try await toolsManager.moveToolsToProject(
                selectedToolIds,
                to: project.id,
                tools: &toolsCopy
            )
            
            // Update the original tools array
            tools = toolsCopy
            
            // Clear selection after successful assignment
            selectedToolIds.removeAll()
            selectedProject = nil
            
        } catch {
            errorMessage = "Failed to assign tools: \(error.localizedDescription)"
        }
        
        isSaving = false
    }
}

// MARK: - Tool Assignment Card
struct ToolAssignmentCard: View {
    let tool: Tool
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Selection Indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .purple : .secondary)
                
                // Tool Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(tool.name)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    HStack(spacing: 8) {
                        if let category = tool.category {
                            Text(category)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        
                        if let serialNumber = tool.serialNumber {
                            Text("• S/N: \(serialNumber)")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Current Project
                    HStack(spacing: 4) {
                        Image(systemName: "building.2")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(tool.projectName ?? "No Project")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Status Badge
                VStack(spacing: 4) {
                    StatusBadge(status: tool.status)
                    
                    if let price = tool.purchasePrice {
                        Text(String(format: "$%.2f", price))
                            .font(.caption2)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    }
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.purple : Color(.systemGray4), lineWidth: isSelected ? 2 : 0.5)
            )
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
} 