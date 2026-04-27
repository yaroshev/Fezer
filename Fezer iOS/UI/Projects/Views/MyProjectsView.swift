import SwiftUI
import UIKit

struct MyProjectsView: View {
    /// When `true` (home map list): no nav bar, umbrella-scoped **projects** (locations in copy only), no toolbar — the home FAB creates a new project in that org.
    var embeddedInMap: Bool = false

    @StateObject private var projectManager = ProjectManager.shared
    @ObservedObject private var profileStore = ProfileContextStore.shared
    @EnvironmentObject private var mapUmbrellaListBridge: MapUmbrellaListBridge
    @State private var showingDeleteAlert = false
    @State private var projectToDelete: Project? = nil
    @State private var projectToEdit: Project? = nil

    var body: some View {
        VStack(spacing: 0) {
            projectsList
        }
        .onAppear {
            projectManager.searchText = ""
        }
        .onChange(of: mapUmbrellaListBridge.createFromFABCount) { _, new in
            guard embeddedInMap, new > 0 else { return }
            Task { await createUmbrellaProjectFromFAB() }
        }
        .modifier(MyProjectsNavChromeModifier(embeddedInMap: embeddedInMap))
        .sheet(item: $projectToEdit) { project in
            EditProjectSheet(project: project)
        }
        .refreshable {
            if embeddedInMap, let org = await resolveUmbrellaOrgId() {
                await projectManager.loadProjectsUmbrella(orgId: org)
            } else {
                await projectManager.refreshProjects()
            }
        }
        .task(id: "\(profileStore.activeProfile.id)-\(String(describing: profileStore.mapScopeOrgId))-\(embeddedInMap)") {
            if embeddedInMap {
                if let org = profileStore.mapScopeOrgId {
                    await projectManager.loadProjectsUmbrella(orgId: org)
                } else if let org = try? await profileStore.resolvedWorkspaceOrgId() {
                    await projectManager.loadProjectsUmbrella(orgId: org)
                } else {
                    await projectManager.loadAllProjects()
                }
            } else if projectManager.projects.isEmpty {
                await projectManager.loadAllProjects()
            }
        }
        .onDisappear {
            if embeddedInMap {
                Task { await projectManager.loadAllProjects() }
            }
        }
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
        .environmentObject(ProjectDetailsMapChromeBridge.inactive)
    }

    // MARK: - List

    private var projectsList: some View {
        Group {
            if embeddedInMap {
                mapEmbeddedUmbrellaProjectsList
            } else {
                standaloneProjectsList
            }
        }
    }

    @ViewBuilder
    private var mapEmbeddedUmbrellaProjectsList: some View {
        if projectManager.isLoading {
            ProgressView("Loading locations…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if projectManager.filteredProjects.isEmpty {
            mapEmptyUmbrellaState
        } else {
            List {
                ForEach(projectManager.filteredProjects) { project in
                    NavigationLink(
                        destination: ProjectDetailsView(project: project)
                            .environmentObject(ProjectDetailsMapChromeBridge.inactive)
                    ) {
                        ProjectRowView(
                            project: project,
                            onTap: nil,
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

    @ViewBuilder
    private var standaloneProjectsList: some View {
        Group {
            if projectManager.isLoading {
                ProgressView("Loading projects…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if projectManager.filteredProjects.isEmpty {
                standaloneEmptyState
            } else {
                List {
                    ForEach(projectManager.filteredProjects) { project in
                        NavigationLink(
                            destination: ProjectDetailsView(project: project)
                                .environmentObject(ProjectDetailsMapChromeBridge.inactive)
                        ) {
                            ProjectRowView(
                                project: project,
                                onTap: nil,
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

    // MARK: - Empty states

    private var mapEmptyUmbrellaState: some View {
        VStack(spacing: 12) {
            Image(systemName: "mappin.slash")
                .font(.system(size: 40))
                .foregroundColor(.secondary)

            Text("No locations")
                .font(.headline)
                .foregroundColor(.primary)

            Text("Create your first location")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var standaloneEmptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder")
                .font(.system(size: 40))
                .foregroundColor(.secondary)

            Text("No Projects")
                .font(.headline)
                .foregroundColor(.primary)

            Text("Create your first project")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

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
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Nav chrome (embedded map = no bar so home switcher is not pushed down)

private struct MyProjectsNavChromeModifier: ViewModifier {
    let embeddedInMap: Bool

    func body(content: Content) -> some View {
        if embeddedInMap {
            content
                .toolbar(.hidden, for: .navigationBar)
        } else {
            content
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Task { await createInstantProjectFromManageEntry() }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(.blue)
                                .font(.title2)
                        }
                    }
                }
        }
    }
}

@MainActor
private func createInstantProjectFromManageEntry() async {
    let projectManager = ProjectManager.shared
    let project = Project(
        name: "New Project",
        description: nil,
        location: nil,
        assignedManagerId: nil,
        isActive: true
    )
    _ = await projectManager.createProject(project)
}

private extension MyProjectsView {
    /// Standalone + toolbar “Create project”
    func createInstantProject() async {
        _ = await projectManager.createProject(
            Project(
                name: "New Project",
                description: nil,
                location: nil,
                assignedManagerId: nil,
                isActive: true
            )
        )
    }

    func resolveUmbrellaOrgId() async -> UUID? {
        if let o = profileStore.mapScopeOrgId { return o }
        return try? await profileStore.resolvedWorkspaceOrgId()
    }

    /// FAB on map list: new **project** (product “location”) under the active umbrella, then reload the scoped list.
    func createUmbrellaProjectFromFAB() async {
        guard embeddedInMap else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard let orgId = await resolveUmbrellaOrgId() else { return }
        let project = Project(
            name: "New location",
            description: nil,
            location: nil,
            assignedManagerId: nil,
            companyId: orgId,
            isActive: true
        )
        _ = await projectManager.createProject(project)
        // Keep list scoped to this org (covers FAB-before-first-load or `reloadListAfterMutation` with unset scope).
        await projectManager.loadProjectsUmbrella(orgId: orgId)
        mapUmbrellaListBridge.onAfterUmbrellaProjectInserted?()
    }
}

#Preview {
    NavigationStack {
        MyProjectsView()
    }
    .environmentObject(MapUmbrellaListBridge())
}
