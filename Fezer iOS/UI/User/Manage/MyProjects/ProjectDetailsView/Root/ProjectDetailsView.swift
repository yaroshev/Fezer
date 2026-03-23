import SwiftUI

/// Entry view for the new Project Details flow.
struct ProjectDetailsView: View {
    @StateObject private var viewModel: ProjectDetailsViewModel
    @Environment(\.updateTabInfo) var updateTabInfo
    @State private var isModeMenuExpanded: Bool = false
    @State private var showAddBlueprintSheet: Bool = false
    // Selected phase for the PM phase switcher
    @State private var selectedPhase: ProjectPhase? = nil
    // Sheet toggles for PM stats bar actions
    @State private var showAttendanceSheet: Bool = false
    @State private var showTasksSheet: Bool = false
    @State private var showTeamsSheet: Bool = false
    @State private var showLocationsSheet: Bool = false

    // Phase creation / editing sheets
    @State private var showingCreatePhase: Bool = false
    @State private var editingPhase: ProjectPhase? = nil
    @State private var showAssignCompanySheet: Bool = false

    init(project: Project) {
        let manager = ModeManager()
        _viewModel = StateObject(wrappedValue: ProjectDetailsViewModel(project: project, modeManager: manager))
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Header: Animate slide up in clear mode
            ProjectDetailsHeader(title: viewModel.project.name, isLoading: viewModel.isLoading) {
                Task { await viewModel.refreshAllData() }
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
                    }
                )
                .padding(.top, 38) // header height so switcher sits just below
                .transition(.move(edge: .top))
                .zIndex(99)
                .blur(radius: isModeMenuExpanded ? 8 : 0)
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

            // Align overlay when in Align mode
            if viewModel.modeManager.activeMode == .align {
                AlignModeView()
                    .environmentObject(viewModel)
                    .transition(.opacity)
            }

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

            // Mode toggle FAB – always visible if there are blueprints
            if !viewModel.blueprints.isEmpty {
                ModeToggleButton(activeMode: $viewModel.modeManager.activeMode, isExpanded: $isModeMenuExpanded)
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
        .onChange(of: viewModel.project.name) { newName in
            updateTabInfo?(newName, "building.2.fill")
        }
        // Bottom inset – stats bar slides up when in Manager mode
        .safeAreaInset(edge: .bottom) {
            Group {
                if viewModel.modeManager.activeMode == .manager {
                    ProjectManagerStatsBar(
                        project: viewModel.project,
                        onShowAttendance: { showAttendanceSheet = true },
                        onShowTasks: { showTasksSheet = true },
                        onShowTeams: { showTeamsSheet = true },
                        onShowLocations: { showLocationsSheet = true }
                    )
                    .transition(.move(edge: .bottom))
                    .blur(radius: isModeMenuExpanded ? 8 : 0)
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
        .sheet(isPresented: $showAttendanceSheet) {
            ProjectAttendanceSheet(project: viewModel.project)
        }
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
            Task { try? await viewModel.refreshBlueprints(phaseId: selectedPhase?.id) }
        }) {
            NewPhaseSheet(project: viewModel.project, mode: .create)
        }
        .sheet(item: $editingPhase, onDismiss: {
            Task { try? await viewModel.refreshBlueprints(phaseId: selectedPhase?.id) }
        }) { phase in
            NewPhaseSheet(project: viewModel.project, mode: .edit(phase))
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
    let isLoading: Bool
    let onReload: () -> Void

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

                Button(action: onReload) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .scaleEffect(0.8)
                            .tint(.accentColor)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.accentColor)
                    }
                }
                .disabled(isLoading)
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

