import SwiftUI

struct MyProjectsView: View {
    @StateObject private var projectManager = ProjectManager.shared
    // Instant creation replaces create-project sheet
    @State private var showingDeleteAlert = false
    @State private var projectToDelete: Project? = nil
    @State private var showingFilterSheet = false
    @State private var projectToEdit: Project? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            // Search and filter section
            searchSection
            
            // Projects list
            projectsList
        }
        .navigationTitle("My Projects")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 4) {
                    Button {
                        Task { await createInstantProject() }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.blue)
                            .font(.title2)
                    }
                    Button {
                        showingFilterSheet = true
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .foregroundColor(.blue)
                            .font(.title2)
                    }
                }
            }
        }
        .sheet(isPresented: $showingFilterSheet) {
            ProjectFilterSheet()
        }
        .sheet(item: $projectToEdit) { project in
            EditProjectSheet(project: project)
        }
        .refreshable {
            await projectManager.refreshProjects()
        }
        .task {
            if projectManager.projects.isEmpty {
                await projectManager.loadProjects()
            }
        }
        // Removed create-project sheet; creation is instantaneous
        .alert("Delete Project", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Deactivate", role: .destructive) {
                if let project = projectToDelete {
                    Task {
                        await projectManager.deleteProject(id: project.id)
                    }
                }
            }
            Button("Delete Permanently", role: .destructive) {
                if let project = projectToDelete {
                    Task {
                        _ = await projectManager.deleteProject(id: project.id, hardDelete: true)
                    }
                }
            }
        } message: {
            Text("Are you sure you want to deactivate this project? It will no longer be available for new clock-ins.")
        }
        .alert("Error", isPresented: $projectManager.showingError) {
            Button("OK") {
                projectManager.clearError()
            }
        } message: {
            Text(projectManager.errorMessage ?? "An unknown error occurred")
        }
    }
    

    
    // MARK: - Search Section
    private var searchSection: some View {
        VStack(spacing: 8) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.subheadline)
                
                TextField("Search projects...", text: $projectManager.searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                    .onChange(of: projectManager.searchText) {
                        Task {
                            await projectManager.searchProjects()
                        }
                    }
                
                if !projectManager.searchText.isEmpty {
                    Button {
                        projectManager.searchText = ""
                        Task {
                            await projectManager.loadProjects()
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
            // Filter toggle
            if projectManager.inactiveProjectsCount > 0 {
                HStack {
                    Toggle("Include Inactive", isOn: $projectManager.includeInactive)
                        .onChange(of: projectManager.includeInactive) {
                            Task {
                                if projectManager.searchText.isEmpty {
                                    await projectManager.loadProjects()
                                } else {
                                    await projectManager.searchProjects()
                                }
                            }
                        }
                    Spacer()
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 4)
    }
    
    // MARK: - Projects List
    private var projectsList: some View {
        Group {
            if projectManager.isLoading {
                ProgressView("Loading projects...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if projectManager.filteredProjects.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(projectManager.filteredProjects) { project in
                        NavigationLink(destination: ProjectDetailsView(project: project)) {
                            ProjectRowView(
                                project: project,
                                onTap: nil, // No tap action needed with NavigationLink
                                onToggleStatus: {
                                    Task {
                                        await projectManager.toggleProjectStatus(id: project.id)
                                    }
                                },
                                onDelete: {
                                    projectToDelete = project
                                    showingDeleteAlert = true
                                }
                            )
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .contextMenu {
                            Button {
                                projectToEdit = project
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
                            Button(role: .destructive) {
                                projectToDelete = project
                                showingDeleteAlert = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(PlainListStyle())
            }
        }
    }
    
    // MARK: - Empty State
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            
            Text("No Projects")
                .font(.headline)
                .foregroundColor(.primary)
            
            Text(projectManager.searchText.isEmpty ? 
                 "Create your first project" : 
                 "No projects match your search")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            if projectManager.searchText.isEmpty {
                Button {
                    Task { await createInstantProject() }
                } label: {
                    Text("Create Project")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(Color.blue)
                        .cornerRadius(8)
                }
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private extension MyProjectsView {
    func createInstantProject() async {
        let baseName = "New Project"
        let project = Project(name: baseName, description: nil, location: nil, assignedManagerId: nil, isActive: true)
        let ok = await projectManager.createProject(project)
        if ok {
            // Optionally scroll to or highlight the new project; ProjectManager reloads list
        }
    }
}

#Preview {
    MyProjectsView()
} 