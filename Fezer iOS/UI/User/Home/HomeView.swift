import SwiftUI
import MapKit
import CoreLocation

struct HomeView: View {
    let user: User
    @Binding var selectedTab: Int

    @Environment(\.openURL) var openURL
    @Environment(\.dismiss) var dismiss

    @StateObject var clockInOutManager = ClockInOutManager.shared
    @StateObject var viewModel = HomeViewModel()
    @StateObject var welcomeVM: WelcomeViewModel
    @StateObject var homeLocationManager = HomeLocationManager()
    @StateObject var projectManager = ProjectManager.shared
    @StateObject var tasksOverviewVM = TasksOverviewViewModel()
    @AppStorage("assignmentUsePriority") var assignmentUsePriority: Bool = false

    @State var showingTaskManagement = false
    @State var activeCreationSheet: CreationSheet? = nil
    @State var searchQuery: String = ""
    @State var isFabExpanded: Bool = false
    @State var showPinsToolbar: Bool = false
    @State var showingSearchView: Bool = false
    @State var showLayersDialog: Bool = false
    @State var showFilterSheet: Bool = false
    @State var isAssignmentExpanded: Bool = false
    @State var activeAssignment: Assignment? = nil
    @State var showAssignmentDetails: Bool = false
    @State var isNavigatingToTasksList: Bool = false
    @State var taskToPush: TaskDetailed? = nil
    @State var isNavigatingToTask: Bool = false
    // Map pin workflow
    @State var draftCoordinate: CLLocationCoordinate2D? = nil
    @State var homePins: [HomeMapPin] = []
    @State var selectedHomePin: HomeMapPin? = nil
    @State var projectToShow: Project? = nil // legacy sheet path (kept for non-map usage)
    @State var projectToPush: Project? = nil
    @State var isNavigatingToProject: Bool = false
    @State var teamToPush: Team? = nil
    @State var isNavigatingToTeam: Bool = false
    @State var pendingInitialLocationText: String? = nil
    @State var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    let geocoder = CLGeocoder()
    // Custom pin editing state
    @State var editingCustomPinId: UUID? = nil
    @State var customEditorSize: CGSize = .zero
    @State var customEditorHasInteracted: Bool = false
    @State var draftChooserSize: CGSize = .zero

    var isOverlayActive: Bool { isFabExpanded || isAssignmentExpanded }
    @Namespace var pinToCardNamespace
    // Active tasks available to me across sources (my tasks + shared)
    private var allActiveTasksForSheet: [TaskDetailed] {
        let merged = mergeTasksPreferRichInfo(
            tasksA: tasksOverviewVM.myTasks.filter { $0.status == .active },
            tasksB: tasksOverviewVM.sharedWithMe.filter { $0.status == .active }
        )
        return merged.sorted { (lhs, rhs) in
            (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
        }
    }

    init(user: User, selectedTab: Binding<Int>) {
        self.user = user
        self._selectedTab = selectedTab
        _welcomeVM = StateObject(wrappedValue: WelcomeViewModel(userId: user.id))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                ZStack(alignment: .bottomLeading) {
                    mapLayer
                        .ignoresSafeArea(edges: [.top])
                    MapPinsToolbarView(isVisible: $showPinsToolbar)
                        .padding(.leading, 12)
                        .padding(.bottom, 140)
                        .zIndex(1500)
                }
                NavigationLink(isActive: $isNavigatingToProject) {
                    if let project = projectToPush {
                        ProjectDetailsView(project: project)
                    } else {
                        EmptyView()
                    }
                } label: { EmptyView() }
                    .hidden()
                NavigationLink(isActive: $isNavigatingToTasksList) {
                    TasksView()
                } label: { EmptyView() }
                    .hidden()
                NavigationLink(isActive: $isNavigatingToTask) {
                    if let task = taskToPush {
                        TaskDetailSheet(task: task)
                    } else {
                        EmptyView()
                    }
                } label: { EmptyView() }
                    .hidden()
                NavigationLink(isActive: $isNavigatingToTeam) {
                    if let team = teamToPush {
                        TeamDetailView(team: team)
                    } else { EmptyView() }
                } label: { EmptyView() }
                .hidden()
                topOverlay
                if isOverlayActive || selectedHomePin?.kind == .project {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .ignoresSafeArea(edges: [.top])
                        .onTapGesture {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isFabExpanded = false
                                isAssignmentExpanded = false
                                // Remove any incomplete draft custom pin to avoid lingering pins
                                cancelCustomPinEditing()
                                selectedHomePin = nil
                            }
                        }
                }
                assignmentOverlay
                quickPreviewOverlay
                projectCardOverlay
                customPinEditorOverlay
                draftTypeChooserOverlay
                fabOverlay
                if !isFabExpanded { miniFabsOverlay.zIndex(2000) }
            }
        }
        .sheet(isPresented: $viewModel.showScoreSheet) {
            MyScoreLeaderboardsSheet()
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $activeCreationSheet) { sheet in
            switch sheet {
            case .task:
                CreateTaskSheet(
                    pinLocation: nil,
                    project: selectedHomePin?.project,
                    onDismiss: { activeCreationSheet = nil }
                )
            case .report:
                CreateReportFlowSheet()
            case .tools:
                UnifiedToolAdditionView { tools, tagIdsPerIndex in
                    do {
                        _ = try await ToolService.shared.addBatch(tools, tagIdsPerIndex: tagIdsPerIndex)
                        NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
                    } catch { }
                }
            case .user:
                AddUserSheet(currentUser: user) { }
            default:
                EmptyView()
            }
        }
        .sheet(isPresented: $showAssignmentDetails) {
            NavigationView {
                if !allActiveTasksForSheet.isEmpty {
                    AssignmentsSummarySheet(
                        tasks: allActiveTasksForSheet,
                        onNavigate: { address in openMaps(to: address) },
                        onView: { task in
                            taskToPush = task
                            isNavigatingToTask = true
                            showAssignmentDetails = false
                        }
                    )
                } else {
                    VStack(spacing: 12) {
                        Text("No active tasks")
                        Button("Open Tasks") { isNavigatingToTasksList = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .navigationTitle("Assignments")
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $clockInOutManager.showClockInFlow) { ClockInFlowView(user: user) }
        .sheet(isPresented: $clockInOutManager.showClockOutFlow) { ClockOutFlowView(user: user) }
        .sheet(item: $projectToShow) { project in
            ProjectDetailsView(project: project)
        }
        .sheet(isPresented: $showFilterSheet) {
            NavigationView { Text("Filters").navigationTitle("Filter") }
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showingSearchView) {
            SearchView(user: user)
        }
        .confirmationDialog("Layers", isPresented: $showLayersDialog, titleVisibility: .visible) {
            Button("Standard") { /* hook for layer change */ }
            Button("Satellite") { /* hook for layer change */ }
            Button("Hybrid") { /* hook for layer change */ }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            homeLocationManager.requestAuthorizationIfNeeded()
            Task { await tasksOverviewVM.loadTasksData(); await updateActiveAssignmentIfNeeded() }
        }
        .task {
            if projectManager.projects.isEmpty {
                await projectManager.loadProjects()
            }
            await buildProjectPins()
        }
        .onChange(of: projectManager.projects) { _ in
            Task { await buildProjectPins() }
        }
        .onChange(of: tasksOverviewVM.myTasks) { _ in
            Task { await updateActiveAssignmentIfNeeded() }
        }
        .onChange(of: tasksOverviewVM.sharedWithMe) { _ in
            Task { await updateActiveAssignmentIfNeeded() }
        }
        .onChange(of: tasksOverviewVM.overdueTasks) { _ in
            Task { await updateActiveAssignmentIfNeeded() }
        }
        .toolbar(isNavigatingToTask ? .hidden : .visible, for: .tabBar)
    }
}

// MARK: - (moved logic into extensions)

enum CreationSheet: String, Identifiable {
    case menu, project, team, task, report, tools, user
    var id: String { rawValue }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(
            user: User(
                id: UUID(),
                email: "user@example.com",
                firstName: "John",
                lastName: "Doe",
                role: .user
            ),
            selectedTab: .constant(0)
        )
    }
}


