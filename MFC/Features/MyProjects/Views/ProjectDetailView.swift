import SwiftUI

// MARK: - Error Placeholder View
struct ErrorPlaceholderView: View {
    let title: String
    let message: String
    let onDismiss: () -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 60))
                    .foregroundColor(.orange)
                
                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                
                Text(message)
                    .font(.headline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button("Close", action: onDismiss)
                    .buttonStyle(.borderedProminent)
            }
            .padding()
            .navigationTitle("Error")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ProjectDetailView: View {
    @StateObject private var viewModel: ProjectDetailViewModel
    @Environment(\.dismiss) private var dismiss
    // Phase editing state
    @State private var editingPhase: ProjectPhase? = nil
    @State private var showingPhaseSheet = false
    
    init(project: Project) {
        self._viewModel = StateObject(wrappedValue: ProjectDetailViewModel(project: project))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Phases Tab Bar
            PhaseTabBarView(
                phases: viewModel.phases,
                selectedPhase: $viewModel.currentPhase,
                onPlusTapped: {
                    editingPhase = nil // create mode
                    showingPhaseSheet = true
                },
                onLongPress: { phase in
                    editingPhase = phase
                    showingPhaseSheet = true
                }
            )
            
            // Interactive Floor Plan
            InteractiveFloorPlanView(viewModel: viewModel, phaseId: viewModel.currentPhase?.id)
            
            // Stats Bar at Bottom
            ProjectStatsBar(viewModel: viewModel)
        }
        .navigationTitle(viewModel.project.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPhaseSheet) {
            if let phaseToEdit = editingPhase {
                NewPhaseSheet(project: viewModel.project, mode: .edit(phaseToEdit))
            } else {
                NewPhaseSheet(project: viewModel.project, mode: .create)
            }
        }
        // Centralised sheet presenter
        .sheet(item: $viewModel.presentedSheet) { sheet in
            Group {
                switch sheet {
                case .taskDetail:
                    if let selectedPin = viewModel.selectedPin {
                        TaskDetailSheet(task: selectedPin.task.toTaskDetailed())
                    } else {
                        ErrorPlaceholderView(
                            title: "No Task Selected",
                            message: "Please select a task pin to view details",
                            onDismiss: { viewModel.presentedSheet = nil }
                        )
                    }
                case .attendance:
                    AttendanceSheet()
                case .activeTasks:
                    ProjectTasksSheet(project: viewModel.project)
                case .completedTasks:
                    CompletedTasksSheet()
                case .addLevel:
                    AddLevelSheet()
                case .addTask:
                    if let currentBlueprint = viewModel.currentBlueprint,
                       let pendingLocation = viewModel.pendingPinLocation {
                        CreateTaskSheet(
                            blueprint: currentBlueprint,
                            pinLocation: pendingLocation,
                            project: viewModel.project,
                            onDismiss: { viewModel.exitPinCreationMode(); viewModel.presentedSheet = nil },
                            onTaskCreated: {
                                // Refresh task pins after successful creation
                                Task {
                                    await viewModel.taskPinManagerAccess.refreshTaskPins(for: viewModel.project.id, layerId: viewModel.currentBlueprint?.id)
                                }
                            }
                        )
                    } else {
                        ErrorPlaceholderView(
                            title: "Pin Creation Error",
                            message: "Unable to create task pin. Please try again.",
                            onDismiss: { viewModel.presentedSheet = nil }
                        )
                    }
                case .createTask:
                    CreateTaskSheet(project: viewModel.project)
                case .addBlueprint:
                    AddBlueprintSheet(
                        project: viewModel.project, 
                        blueprintService: viewModel.blueprintServiceAccess,
                        currentPhase: viewModel.currentPhase
                    )
                case .createPhase:
                    NewPhaseSheet(project: viewModel.project, mode: .create)
                case .editPhase(let phase):
                    NewPhaseSheet(project: viewModel.project, mode: .edit(phase))
                case .taskFilters:
                    TaskFiltersSheet()
                case .editProject:
                    EditProjectSheet(project: viewModel.project)
                }
            }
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
