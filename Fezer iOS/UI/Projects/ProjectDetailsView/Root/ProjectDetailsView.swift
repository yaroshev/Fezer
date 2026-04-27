import SwiftUI

/// Entry view for the new Project Details flow.
struct ProjectDetailsView: View {
    @StateObject private var viewModel: ProjectDetailsViewModel
    @Environment(\.updateTabInfo) var updateTabInfo
    @EnvironmentObject private var projectDetailsMapChrome: ProjectDetailsMapChromeBridge
    @State private var showAddBlueprintSheet: Bool = false
    // Selected phase for the PM phase switcher
    @State private var selectedPhase: ProjectPhase? = nil
    // Sheet toggles for PM stats bar actions
    @State private var showTasksSheet: Bool = false
    @State private var showTeamsSheet: Bool = false
    @State private var showLocationsSheet: Bool = false

    // Phase creation / editing sheets
    @State private var showingCreatePhase: Bool = false
    @State private var editingPhase: ProjectPhase? = nil
    @State private var showAssignCompanySheet: Bool = false
    @State private var showProjectSettings: Bool = false
    @State private var phasePendingDelete: ProjectPhase? = nil
    @State private var showUnassignedLabelSheet = false
    @State private var draftUnassignedLabel = ""

    init(project: Project) {
        let manager = ModeManager()
        _viewModel = StateObject(wrappedValue: ProjectDetailsViewModel(project: project, modeManager: manager))
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Header: Animate slide up in clear mode
            ProjectDetailsHeader(title: viewModel.project.name) {
                showProjectSettings = true
            }
                .environmentObject(viewModel)
                .offset(y: viewModel.modeManager.activeMode == .clear ? -60 : 0)
                .opacity(viewModel.modeManager.activeMode == .clear ? 0 : 1)
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: viewModel.modeManager.activeMode)

            // Phase switcher – appears just below header when in PM mode
            if viewModel.modeManager.activeMode == .manager {
                ProjectPhaseSwitcherBar(
                    phases: viewModel.phases,
                    selectedPhase: Binding(
                        get: { selectedPhase },
                        set: { newPhase in
                            selectedPhase = newPhase
                            Task { try? await viewModel.refreshBlueprints(phaseId: newPhase?.id) }
                        }
                    ),
                    onAddPhase: {
                        showingCreatePhase = true
                    },
                    onEditPhase: { phase in
                        editingPhase = phase
                    },
                    onDeletePhase: { phase in
                        phasePendingDelete = phase
                    },
                    unassignedTitle: viewModel.project.displayUnassignedPhaseTitle,
                    onEditUnassigned: {
                        draftUnassignedLabel = viewModel.project.unassignedPhaseLabel ?? ""
                        showUnassignedLabelSheet = true
                    }
                )
                .padding(.top, 38) // header height so switcher sits just below
                .transition(.move(edge: .top))
                .zIndex(99)
                .blur(radius: projectDetailsMapChrome.isModeMenuExpanded ? 8 : 0)
            }

            // Main canvas – either the actual viewfinder or a loading placeholder
            Group {
                let pinManager = AlignmentPinManager.shared
                if viewModel.alignmentScope.count >= 2,
                   let firstId = viewModel.alignmentScope.first,
                   let secondId = viewModel.alignmentScope.dropFirst().first,
                   pinManager.hasAlignment(between: firstId, and: secondId) {
                    
                } else if let file = viewModel.currentFile {
                    ViewfinderContainer(file: file)
                        .ignoresSafeArea()
                } else if viewModel.isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.accentColor)
                } else if viewModel.blueprints.isEmpty {
                    EmptyBlueprintsView(
                        onAddBlueprint: { showAddBlueprintSheet = true },
                        currentPhase: viewModel.phases.first // or nil if no phase context
                    )
                } else {
                    Color(.systemBackground)
                        .ignoresSafeArea()
                        .overlay(
                            Text("No blueprints available")
                                .foregroundColor(.secondary)
                        )
                }
            }
            // Without a flexible min size, the canvas (e.g. `ProgressView()` while loading) collapses to intrinsic
            // height; the `ZStack` then shrinks and the system centers it, so the header reads as “mid-screen”.
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Pages sidebar overlay when in Pages mode
            Group {
                if viewModel.modeManager.activeMode == .pages {
                    PagesModeView()
                        .environmentObject(viewModel)
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing),
                            removal: .move(edge: .trailing)
                        ))
                        .zIndex(1000)
                }
            }

            // PM mode no longer uses a full-screen overlay – components inserted via safeAreaInset

            // Clear overlay (renders nothing but keeps blueprint view)
            if viewModel.modeManager.activeMode == .clear {
                ClearModeView()
                    .transition(.opacity)
            }

            // Reports overlay when in Reports mode
            if viewModel.modeManager.activeMode == .reports {
                ReportsModeView()
                    .environmentObject(viewModel)
                    .transition(.opacity)
            }

            // Mode menu (floating FAB only when not hosted by map bottom query row)
            if !viewModel.blueprints.isEmpty {
                ModeToggleButton(
                    activeMode: $viewModel.modeManager.activeMode,
                    isExpanded: $projectDetailsMapChrome.isModeMenuExpanded,
                    showsMainFAB: !projectDetailsMapChrome.mapScoped
                )
                    .environmentObject(viewModel)
                    .opacity(viewModel.modeManager.activeMode == .pages ? 0 : 1)
                    .animation(.easeInOut(duration: 0.2), value: viewModel.modeManager.activeMode)
            }

            // Inline error banner (appears at the very top)
            if let err = viewModel.errorMessage {
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.yellow)
                        Text(err)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Button(role: .cancel) {
                            withAnimation { viewModel.clearError() }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Spacer()
                }
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(200)
            }
            
            // Inline info banner (appears at the very top)
            if let info = viewModel.infoMessage {
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        Text(info)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Button(role: .cancel) {
                            withAnimation { viewModel.clearInfo() }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Spacer()
                }
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(200)
            }
        }
        .navigationBarHidden(true)
        .toolbar(viewModel.modeManager.activeMode == .clear ? .hidden : .visible, for: .tabBar)
        .onAppear {
            updateTabInfo?(viewModel.project.name, "building.2.fill")
        }
        .onChange(of: viewModel.project.name) { _, newName in
            updateTabInfo?(newName, "building.2.fill")
        }
        .onAppear {
            projectDetailsMapChrome.noteProjectDetailsAppeared(activeMode: viewModel.modeManager.activeMode)
            projectDetailsMapChrome.attachDetailsViewModel(viewModel)
        }
        .onDisappear {
            projectDetailsMapChrome.noteProjectDetailsDisappeared()
        }
        .onChange(of: viewModel.modeManager.activeMode) { _, mode in
            projectDetailsMapChrome.updateActiveMode(mode)
        }
        // Bottom inset – stats bar slides up when in Manager mode
        .safeAreaInset(edge: .bottom) {
            Group {
                if viewModel.modeManager.activeMode == .manager {
                    ProjectManagerStatsBar(
                        project: viewModel.project,
                        onShowTasks: { showTasksSheet = true },
                        onShowTeams: { showTeamsSheet = true },
                        onShowLocations: { showLocationsSheet = true }
                    )
                    // Map hosts the query row below project details; reserve full floating row height + gap (matches `HomeView` chrome) so the bar doesn’t overlap these buttons.
                    .padding(.bottom, projectDetailsMapChrome.mapScoped ? 90 : 10)
                    .transition(.move(edge: .bottom))
                    .blur(radius: projectDetailsMapChrome.isModeMenuExpanded ? 8 : 0)
                } else {
                    Divider()
                }
            }
        }
        // Remove previous safeAreaInset for phase switcher
        .sheet(isPresented: $showAddBlueprintSheet, onDismiss: {
            // Refresh list after adding
            Task { try? await viewModel.refreshBlueprints(phaseId: viewModel.phases.first?.id) }
        }) {
            AddBlueprintSheet(
                project: viewModel.project,
                blueprintService: viewModel.blueprintServiceAccess,
                currentPhase: viewModel.phases.first
            )
        }
        // --- PM mode related sheets ---
        .sheet(isPresented: $showTasksSheet) {
            ProjectTasksSheet(project: viewModel.project)
        }
        .sheet(isPresented: $showTeamsSheet) {
            ProjectTeamsSheet(project: viewModel.project)
        }
        .sheet(isPresented: $showLocationsSheet) {
            locationsSheet
        }
        .sheet(isPresented: $showingCreatePhase, onDismiss: {
            Task { await viewModel.refreshPhasesAfterMutation(blueprintPhaseId: selectedPhase?.id) }
        }) {
            NewPhaseSheet(project: viewModel.project, mode: .create)
        }
        .sheet(item: $editingPhase, onDismiss: {
            Task { await viewModel.refreshPhasesAfterMutation(blueprintPhaseId: selectedPhase?.id) }
        }) { phase in
            NewPhaseSheet(project: viewModel.project, mode: .edit(phase))
        }
        .sheet(isPresented: $showProjectSettings) {
            ProjectSettingsView(project: viewModel.project) {
                await viewModel.refreshAllData()
            }
        }
        .confirmationDialog(
            "Delete phase?",
            isPresented: Binding(
                get: { phasePendingDelete != nil },
                set: { if !$0 { phasePendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                guard let phase = phasePendingDelete else { return }
                phasePendingDelete = nil
                Task {
                    await viewModel.deletePhase(phase)
                    await MainActor.run { selectedPhase = viewModel.selectedPhase }
                }
            }
            Button("Cancel", role: .cancel) {
                phasePendingDelete = nil
            }
        } message: {
            if let name = phasePendingDelete?.name {
                Text("“\(name)” will be removed. Drawings stay on the project and can be moved to another phase.")
            }
        }
        .sheet(isPresented: $showUnassignedLabelSheet) {
            NavigationStack {
                Form {
                    Section {
                        TextField("Unassigned", text: $draftUnassignedLabel, prompt: Text("Unassigned"))
                    } footer: {
                        Text("Label for drawings without a phase. Leave empty to use the default.")
                    }
                }
                .navigationTitle("Unassigned bucket")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showUnassignedLabelSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            Task {
                                await viewModel.saveUnassignedPhaseLabel(draftUnassignedLabel)
                                showUnassignedLabelSheet = false
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Locations Sheet

    @ViewBuilder
    private var locationsSheet: some View {
        let project = viewModel.project
        if let companyId = project.companyId {
            NavigationStack {
                LocationsView(
                    projectId: project.id,
                    companyId: companyId,
                    projectName: project.name,
                    onDismiss: { showLocationsSheet = false }
                )
            }
        } else {
            NavigationStack {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "building.2.crop.circle")
                        .font(.system(size: 48))
                        .foregroundStyle(.tertiary)
                    Text("Company Required")
                        .font(.title3.bold())
                    Text("Assign this project to a company before adding locations.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        showAssignCompanySheet = true
                    } label: {
                        Label("Assign Company", systemImage: "building.2")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 8)
                    Spacer()
                }
                .padding()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { showLocationsSheet = false }
                    }
                }
                .sheet(isPresented: $showAssignCompanySheet, onDismiss: {
                    Task { await viewModel.refreshProject() }
                }) {
                    EditProjectSheet(project: viewModel.project)
                }
            }
        }
    }
}

// MARK: - Custom Nav Bar

private struct ProjectDetailsHeader: View {
    @Environment(\.presentationMode) private var presentationMode
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    // Access the global list of projects so we can present them in a menu
    @ObservedObject private var projectManager = ProjectManager.shared
    let title: String
    let onSettings: () -> Void

    var body: some View {
        ZStack {
            HStack {
                Button(action: {
                    // If in Pages mode, exit Pages mode instead of dismissing
                    if viewModel.modeManager.activeMode == .pages {
                        withAnimation {
                            viewModel.modeManager.activeMode = .none
                        }
                    } else {
                        presentationMode.wrappedValue.dismiss()
                    }
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.accentColor)
                    Text("My Projects")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(.accentColor)
                }
                Spacer()

                Button(action: onSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.accentColor)
                }
                .accessibilityLabel("Project settings")
            }

            HStack {
                Spacer()
                // Centre title with dropdown menu for project switching
                Menu {
                    // List all projects – the current project will be shown disabled
                    ForEach(projectManager.projects) { project in
                        Button {
                            viewModel.switchProject(to: project)
                        } label: {
                            if project.id == viewModel.project.id {
                                Label(project.name, systemImage: "checkmark")
                            } else {
                                Text(project.name)
                            }
                        }
                        .disabled(project.id == viewModel.project.id)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(title)
                            .font(.system(size: 18, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.primary)
                }
                Spacer()
            }
        }
        .frame(height: 38)
        .padding(.horizontal, 12)
        .background(Color(.systemBackground))
        .overlay(Divider(), alignment: .bottom)
        .zIndex(100)
        .task {
            if projectManager.projects.isEmpty {
                await projectManager.loadProjects()
            }
        }
    }
}

