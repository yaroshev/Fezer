import SwiftUI
import MapKit
import CoreLocation

private struct Assignment: Identifiable, Equatable {
    let id: UUID
    let projectName: String
    let address: String
    let taskSummary: String
    let whenText: String?
    var isNew: Bool = false
    let taskId: UUID?

    init(
        id: UUID,
        projectName: String,
        address: String,
        taskSummary: String,
        whenText: String? = nil,
        isNew: Bool = false,
        taskId: UUID? = nil
    ) {
        self.id = id
        self.projectName = projectName
        self.address = address
        self.taskSummary = taskSummary
        self.whenText = whenText
        self.isNew = isNew
        self.taskId = taskId
    }
}

struct HomeView: View {
    let user: User
    @Binding var selectedTab: Int

    @Environment(\.openURL) private var openURL

    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @StateObject private var viewModel = HomeViewModel()
    @StateObject private var welcomeVM: WelcomeViewModel
    @StateObject private var homeLocationManager = HomeLocationManager()
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var tasksOverviewVM = TasksOverviewViewModel()

    @State private var showingTaskManagement = false
    @State private var activeCreationSheet: CreationSheet? = nil
    @State private var searchQuery: String = ""
    @State private var isFabExpanded: Bool = false
    @State private var showPinsToolbar: Bool = false
    @State private var showingSearchView: Bool = false
    @State private var showLayersDialog: Bool = false
    @State private var showFilterSheet: Bool = false
    @State private var isAssignmentExpanded: Bool = false
    @State private var activeAssignment: Assignment? = nil
    @State private var showAssignmentDetails: Bool = false
    @State private var isNavigatingToTasksList: Bool = false
    @State private var taskToPush: TaskDetailed? = nil
    @State private var isNavigatingToTask: Bool = false
    // Map pin workflow
    @State private var draftCoordinate: CLLocationCoordinate2D? = nil
    @State private var homePins: [HomeMapPin] = []
    @State private var selectedHomePin: HomeMapPin? = nil
    @State private var projectToShow: Project? = nil // legacy sheet path (kept for non-map usage)
    @State private var projectToPush: Project? = nil
    @State private var isNavigatingToProject: Bool = false
    @State private var pendingInitialLocationText: String? = nil
    @State private var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    private let geocoder = CLGeocoder()

    private var isOverlayActive: Bool { isFabExpanded || isAssignmentExpanded }
    @Namespace private var pinToCardNamespace

    init(user: User, selectedTab: Binding<Int>) {
        self.user = user
        self._selectedTab = selectedTab
        _welcomeVM = StateObject(wrappedValue: WelcomeViewModel(userId: user.id))
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .top) {
                ZStack(alignment: .bottomLeading) {
                    mapLayer
                        .ignoresSafeArea(edges: [.top])
                    // Precise dropping handled directly on MKMapView via UIDropInteraction now
                    // Redesigned toolbar sits above FAB stack
                    MapPinsToolbarView(isVisible: $showPinsToolbar)
                        .padding(.leading, 12)
                        .padding(.bottom, 140)
                        .zIndex(1500)
                }
                // Hidden nav link to push Project Details (requirement #3)
                NavigationLink(isActive: $isNavigatingToProject) {
                    if let project = projectToPush {
                        ProjectDetailsView(project: project)
                    } else {
                        EmptyView()
                    }
                } label: { EmptyView() }
                    .hidden()
                // Hidden nav link to push Task List
                NavigationLink(isActive: $isNavigatingToTasksList) {
                    TaskListView()
                } label: { EmptyView() }
                    .hidden()
                // Hidden nav link to push Task Details
                NavigationLink(isActive: $isNavigatingToTask) {
                    if let task = taskToPush {
                        TaskDetailSheet(task: task)
                    } else {
                        EmptyView()
                    }
                } label: { EmptyView() }
                    .hidden()
                topOverlay
                // Tap-away overlay captures taps to collapse active overlays and dismiss project card
                if isOverlayActive || selectedHomePin?.kind == .project {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isFabExpanded = false
                                isAssignmentExpanded = false
                                selectedHomePin = nil
                            }
                        }
                }
                assignmentOverlay
                quickPreviewOverlay
                projectCardOverlay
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
            case .menu:
                CreateNewSheet(actions: buildCreateActions())
                    .presentationDetents([.medium, .large])
            case .project:
                AddProjectSheet(
                    initialLocation: pendingInitialLocationText,
                    onCreated: { project in
                        if let coord = draftCoordinate {
                            let pin = HomeMapPin(id: UUID(), coordinate: coord, kind: .project, project: project)
                            homePins.append(pin)
                            selectedHomePin = pin
                            draftCoordinate = nil
                        }
                        pendingInitialLocationText = nil
                    }
                )
            case .team:
                CreateTeamView()
            case .task:
                CreateTaskSheet(
                    pinLocation: nil,
                    project: selectedHomePin?.project,
                    onDismiss: { activeCreationSheet = nil }
                )
            case .report:
                CreateReportFlowSheet()
            case .tools:
                UnifiedToolAdditionView { _ in }
            case .user:
                AddUserSheet(currentUser: user) { }
            }
        }
        .sheet(isPresented: $showAssignmentDetails) {
            NavigationView {
                VStack(alignment: .leading, spacing: 16) {
                    if let assignment = activeAssignment {
                        Text("Assignment Details")
                            .font(.title2).bold()
                        Text("Project: \(assignment.projectName)")
                            .font(.headline)
                        Text("Address: \(assignment.address)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text(assignment.taskSummary)
                            .font(.body)
                            .padding(.top, 4)
                        Button(action: { openMaps(to: assignment.address) }) {
                            Label("Navigate in Maps", systemImage: "map")
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                    } else {
                        VStack(spacing: 12) {
                            Text("No assignment selected")
                            Button("Create Assignment") { activeCreationSheet = .task }
                        }
                        Spacer()
                    }
                }
                .padding()
                .navigationTitle("Assignment")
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
    }

    private var topOverlay: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: { viewModel.showScoreSheet = true }) {
                    Text("82")
                        .font(.headline)
                        .monospacedDigit()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color(.systemGray6))
                        )
                }
                .buttonStyle(.plain)

                Button(action: { showingSearchView = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        Text("Search")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.systemGray6))
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SettingsView(user: user)) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.systemGray6))
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            Spacer()
        }
    }

    private var fabOverlay: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 12) {
                    if isFabExpanded {
                        Button(action: { activeCreationSheet = .menu }) {
                            labelChip(title: "Create New", systemImage: "plus")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.15), value: isFabExpanded)
                        ClockInFABChip(clockInOutManager: clockInOutManager) {
                            if clockInOutManager.isClockedIn {
                                clockInOutManager.startClockOutProcess()
                            } else {
                                clockInOutManager.startClockInProcess()
                            }
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.10), value: isFabExpanded)
                        Button(action: { showLayersDialog = true }) {
                            labelChip(title: "Layers", systemImage: "square.stack.3d.up")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.05), value: isFabExpanded)
                        Button(action: { showFilterSheet = true }) {
                            labelChip(title: "Filter", systemImage: "line.3.horizontal.decrease.circle")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.0), value: isFabExpanded)
                    }
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            let willOpen = !isFabExpanded
                            isFabExpanded.toggle()
                            if willOpen { isAssignmentExpanded = false }
                        }
                    }) {
                        Image(systemName: isFabExpanded ? "xmark" : "plus")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
                    }
                    .accessibilityIdentifier("fabButton")
                }
                .padding(.trailing, 16)
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Two mini FABs (25% smaller -> 42px)
    private var miniFabsOverlay: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: 10) {
                    Button(action: { homeLocationManager.recenterOnUser() }) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                    }
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showPinsToolbar.toggle()
                            if showPinsToolbar { isFabExpanded = false; isAssignmentExpanded = false }
                        }
                    }) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(showPinsToolbar ? Color.red : Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                    }
                }
                .padding(.trailing, 16)
                .padding(.bottom, 92)
            }
        }
    }

    private var assignmentOverlay: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                assignmentToaster
                    .padding(.trailing, 84)
                    .padding(.bottom, 24)
            }
        }
    }

    private var quickPreviewOverlay: some View {
        Group {
            if let pin = selectedHomePin {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Group {
                            if pin.kind != .project {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 8) {
                                        Image(systemName: pin.kind == .project ? "building.2.fill" : pin.kind == .task ? "checkmark.seal.fill" : pin.kind == .team ? "person.3.fill" : "mappin.and.ellipse")
                                            .foregroundColor(.blue)
                                        Text(titleFor(pin))
                                            .font(.system(size: 16, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    if let subtitle = subtitleFor(pin) {
                                        Text(subtitle)
                                            .font(.system(size: 13))
                                            .foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                    HStack(spacing: 10) {
                                        Button(action: { selectedHomePin = nil }) {
                                            Label("Close", systemImage: "xmark.circle.fill")
                                        }
                                        .buttonStyle(.bordered)
                                        if let address = pin.project?.location, !address.isEmpty {
                                            Button(action: { openMaps(to: address) }) {
                                                Label("Navigate", systemImage: "map")
                                            }
                                            .buttonStyle(.bordered)
                                        }
                                        if let project = pin.project {
                                            Button(action: { projectToShow = project }) {
                                                Label("View Project", systemImage: "arrow.right.circle.fill")
                                            }
                                            .buttonStyle(.borderedProminent)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(.ultraThinMaterial)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                                .padding(.trailing, 16)
                                .padding(.bottom, 24)
                            }
                        }
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: selectedHomePin != nil)
        .allowsHitTesting(selectedHomePin != nil)
    }

    private func labelChip(title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    Capsule().fill(Color.black.opacity(0.7))
                )
            Image(systemName: systemImage)
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.blue)
                .clipShape(Circle())
        }
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
    }

    private func searchAndZoom() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        geocoder.geocodeAddressString(query) { placemarks, error in
            guard error == nil, let location = placemarks?.first?.location else { return }
            DispatchQueue.main.async {
                homeLocationManager.region = MKCoordinateRegion(
                    center: location.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                )
            }
        }
    }

    private var assignmentToaster: some View {
        let hasAssignment = activeAssignment != nil
        return Group {
            if isAssignmentExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            if let assignment = activeAssignment {
                                Text("Assigned: \(assignment.projectName)")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(assignment.address)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                if let when = assignment.whenText, !when.isEmpty {
                                    Text(when)
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                // Row of pill-style actions
                                HStack(spacing: 10) {
                                    PillActionButton(systemImage: "location.fill", title: "Navigate", tint: .blue, isFilled: true) {
                                        openMaps(to: assignment.address)
                                    }
                                    if let taskId = assignment.taskId {
                                        PillActionButton(systemImage: "doc.text.magnifyingglass", title: "View", tint: .blue, isFilled: false) {
                                            Task { await openTask(withId: taskId) }
                                        }
                                    }
                                    PillActionButton(systemImage: "list.bullet", title: "Tasks", tint: .blue, isFilled: false) {
                                        isNavigatingToTasksList = true
                                    }
                                }
                                .padding(.top, 6)
                            } else {
                                Text("No assignments")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("Tap to create a new assignment")
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer(minLength: 8)
                        if activeAssignment == nil {
                            Button(action: { activeCreationSheet = .task }) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.blue)
                            }
                            .buttonStyle(.plain)
                            Button(action: { isNavigatingToTasksList = true }) {
                                Label("Tasks", systemImage: "list.bullet")
                                    .labelStyle(.titleAndIcon)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    if let assignment = activeAssignment {
                        Divider()
                        Text(assignment.taskSummary)
                            .font(.system(size: 14))
                            .foregroundColor(.primary)
                            .lineLimit(3)
                            .onTapGesture { showAssignmentDetails = true }
                    }
                }
                .padding(12)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                .onTapGesture {
                    if activeAssignment == nil {
                        activeCreationSheet = .task
                    } else {
                        showAssignmentDetails = true
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                HStack(spacing: 10) {
                    Image(systemName: hasAssignment ? "tray.full" : "tray")
                        .font(.system(size: 16, weight: .semibold))
                    if let assignment = activeAssignment {
                        Text("Assignment • \(assignment.projectName)")
                            .lineLimit(1)
                            .font(.system(size: 15, weight: .semibold))
                    } else {
                        Text("No assignments")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
                .overlay(alignment: .topTrailing) {
                    if let assignment = activeAssignment, assignment.isNew {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 10, height: 10)
                            .offset(x: 4, y: -4)
                            .transition(.opacity)
                    }
                }
                .onTapGesture {
                    if var assignment = activeAssignment, assignment.isNew {
                        assignment.isNew = false
                        activeAssignment = assignment
                    }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isAssignmentExpanded = true
                        isFabExpanded = false
                    }
                }
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: isAssignmentExpanded)
    }

    private func openMaps(to address: String) {
        let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?daddr=\(encoded)") {
            openURL(url)
        }
    }

    private func openTask(withId id: UUID) async {
        do {
            let task = try await TaskService.shared.fetchTask(id: id)
            await MainActor.run {
                taskToPush = task
                isNavigatingToTask = true
            }
        } catch {
            await MainActor.run { isNavigatingToTasksList = true }
        }
    }

    // MARK: - Active Assignment Computation
    private func updateActiveAssignmentIfNeeded() async {
        // Choose the user's current task: prefer active, fallback to nearest overdue, else earliest upcoming
        let activeOrOverdue = Array(Set(tasksOverviewVM.overdueTasks + tasksOverviewVM.myTasks.filter { $0.status == .active }))
        let selected: TaskDetailed? = activeOrOverdue.sorted { lhs, rhs in
            if lhs.isOverdue && !rhs.isOverdue { return true }
            if !lhs.isOverdue && rhs.isOverdue { return false }
            return (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
        }.first ?? tasksOverviewVM.myTasks.filter { $0.status == .upcoming }.sorted { (lhs, rhs) in
            (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
        }.first

        await MainActor.run {
            if let task = selected {
                let projectName = task.projectName ?? "Project"
                let address: String = {
                    if let pid = task.projectId, let project = projectManager.projects.first(where: { $0.id == pid }), let loc = project.location, !loc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return loc
                    }
                    return "No location provided"
                }()
                let whenText: String = {
                    if let due = task.formattedDueDate { return "Due: \(due)" }
                    return ""
                }()
                let whatText: String = {
                    if let desc = task.description, !desc.isEmpty { return desc }
                    return task.title
                }()
                activeAssignment = Assignment(
                    id: task.id,
                    projectName: projectName,
                    address: address,
                    taskSummary: whatText,
                    whenText: whenText,
                    isNew: true,
                    taskId: task.id
                )
            } else {
                activeAssignment = nil
            }
        }
    }

    // Removed legacy board views (MyBoard/MyTeam/MyReports/Inventory/CommandCenter)

    private func buildCreateActions() -> [CreateNewAction] {
        [
            CreateNewAction(title: "Project", systemImage: "plus.square", tint: .blue) { activeCreationSheet = .project },
            CreateNewAction(title: "Team", systemImage: "person.2.badge.plus", tint: .blue) { activeCreationSheet = .team },
            CreateNewAction(title: "Task", systemImage: "plus.circle", tint: .blue) { activeCreationSheet = .task },
            CreateNewAction(title: "Report", systemImage: "doc.badge.plus", tint: .blue) { activeCreationSheet = .report },
            CreateNewAction(title: "Tool", systemImage: "wrench.and.screwdriver", tint: .blue) { activeCreationSheet = .tools },
            CreateNewAction(title: "User", systemImage: "person.crop.circle.badge.plus", tint: .blue) { activeCreationSheet = .user }
        ]
    }

    private var mapPins: [HomeMapPin] {
        var pins = homePins
        if let coord = draftCoordinate {
            pins.append(HomeMapPin(id: UUID(), coordinate: coord, kind: .draft))
        }
        return pins
    }

    private func titleFor(_ pin: HomeMapPin) -> String {
        switch pin.kind {
        case .project: return pin.project?.name ?? "Project"
        case .task: return "Task"
        case .team: return "Team"
        case .inventory: return "Inventory"
        case .store: return "Store"
        case .draft: return "Selected Location"
        }
    }

    private func subtitleFor(_ pin: HomeMapPin) -> String? {
        switch pin.kind {
        case .project:
            return pin.project?.displayLocation
        case .task, .team, .inventory, .store:
            return nil
        case .draft:
            return pendingInitialLocationText
        }
    }

    // MARK: - Extracted layers to help the SwiftUI type checker
    @ViewBuilder
    private var mapLayer: some View {
        HomeMapView(
            region: $homeLocationManager.region,
            selectedPin: $selectedHomePin,
            pins: mapPins,
            namespace: pinToCardNamespace,
            onSelectPin: { pin in
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    selectedHomePin = pin
                    isFabExpanded = false
                    isAssignmentExpanded = false
                }
                // Smooth zoom to the selected pin
                let currentSpan = homeLocationManager.region.span
                let targetSpan = MKCoordinateSpan(latitudeDelta: max(currentSpan.latitudeDelta * 0.35, 0.01),
                                                  longitudeDelta: max(currentSpan.longitudeDelta * 0.35, 0.01))
                withAnimation(.easeInOut(duration: 0.35)) {
                    homeLocationManager.region = MKCoordinateRegion(
                        center: pin.coordinate,
                        span: targetSpan
                    )
                }
            },
            onLongPressLocation: { coord in
                let gen = UIImpactFeedbackGenerator(style: .medium)
                gen.impactOccurred()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    isFabExpanded = false
                    isAssignmentExpanded = false
                    draftCoordinate = coord
                }
                // If user dropped a specific pin kind recently, infer from pendingInitialLocationText marker
                let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
                    if let pm = placemarks?.first {
                        let parts = [pm.name, pm.locality, pm.administrativeArea, pm.country].compactMap { $0 }
                        pendingInitialLocationText = parts.joined(separator: ", ")
                    } else {
                        pendingInitialLocationText = String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
                    }
                }
                // Show creation menu promptly
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    activeCreationSheet = .menu
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    if activeCreationSheet == nil { withAnimation(.easeOut) { draftCoordinate = nil } }
                }
            },
            onDropItem: { kind, coord in
                let gen = UIImpactFeedbackGenerator(style: .medium)
                gen.impactOccurred()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    isFabExpanded = false
                    isAssignmentExpanded = false
                    draftCoordinate = coord
                }
                // Pre-fill readable text for the dropped location
                let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
                    if let pm = placemarks?.first {
                        let parts = [pm.name, pm.locality, pm.administrativeArea, pm.country].compactMap { $0 }
                        pendingInitialLocationText = parts.joined(separator: ", ")
                    } else {
                        pendingInitialLocationText = String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    activeCreationSheet = .menu
                }
            },
            onNavigateToAddress: { address in openMaps(to: address) },
            onViewProject: { project in
                projectToPush = project
                isNavigatingToProject = true
            },
            onOpenTasks: { _ in
                isNavigatingToTasksList = true
            },
            onOpenReports: { _ in
                activeCreationSheet = .report
            }
        )
    }

    @ViewBuilder
    private var projectCardOverlay: some View {
        if let pin = selectedHomePin, pin.kind == .project, let project = pin.project {
            VStack {
                Spacer()
                ProjectPinQuickStatsCard(
                    project: project,
                    onNavigate: { address in openMaps(to: address) },
                    onViewProject: { proj in
                        projectToPush = proj
                        isNavigatingToProject = true
                    },
                    onTapPeople: {
                        activeCreationSheet = nil
                        projectToPush = project
                        isNavigatingToProject = true
                    },
                    onTapInventory: {
                        isNavigatingToTasksList = false
                        activeCreationSheet = .tools
                    },
                    onTapAttention: {
                        activeCreationSheet = .report
                    }
                )
                .matchedGeometryEffect(id: pin.id, in: pinToCardNamespace)
                Spacer()
            }
            .transition(.identity)
            .zIndex(1000)
        }
    }
}

// MARK: - Project Pins and Geocoding
extension HomeView {
    private func buildProjectPins() async {
        let projects = projectManager.projects
        var pins: [HomeMapPin] = []

        for project in projects {
            guard let address = project.location, !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            if let cached = geocodeCache[address] {
                pins.append(HomeMapPin(id: UUID(), coordinate: cached, kind: .project, project: project))
                continue
            }

            if let coord = await geocodeAddress(address) {
                pins.append(HomeMapPin(id: UUID(), coordinate: coord, kind: .project, project: project))
                await MainActor.run { geocodeCache[address] = coord }
            }
        }

        await MainActor.run { homePins = pins }
    }

    private func geocodeAddress(_ address: String) async -> CLLocationCoordinate2D? {
        await withCheckedContinuation { continuation in
            geocoder.geocodeAddressString(address) { placemarks, _ in
                let coord = placemarks?.first?.location?.coordinate
                continuation.resume(returning: coord)
            }
        }
    }
}

private enum CreationSheet: String, Identifiable {
    case menu, project, team, task, report, tools, user
    var id: String { rawValue }
}

// MARK: - FAB Clock In Chip
private struct ClockInFABChip: View {
    @ObservedObject var clockInOutManager: ClockInOutManager
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                pillView
                Image(systemName: "clock")
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(clockIconBackgroundColor)
                    .clipShape(Circle())
            }
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var pillView: some View {
        Group {
            if clockInOutManager.isClockedIn, let clockIn = clockInOutManager.clockInTime {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(elapsedString(since: clockIn, now: context.date))
                        .font(.system(size: 15, weight: .semibold, design: .default))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(Capsule().fill(Color.green))
                }
            } else {
                Text("Clock In")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Capsule().fill(Color.black.opacity(0.7)))
            }
        }
    }

    private var clockIconBackgroundColor: Color {
        clockInOutManager.isClockedIn ? .red : .green
    }

    private func elapsedString(since start: Date, now: Date) -> String {
        let interval = max(0, Int(now.timeIntervalSince(start)))
        let hours = interval / 3600
        let minutes = (interval % 3600) / 60
        let seconds = interval % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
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

// MARK: - Reusable pill action button (icon + text in capsule)
private struct PillActionButton: View {
    let systemImage: String
    let title: String
    let tint: Color
    let isFilled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(isFilled ? .white : tint)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                Capsule(style: .continuous)
                    .fill(isFilled ? tint : tint.opacity(0.12))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isFilled ? Color.clear : tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(0.06), radius: 4, x: 0, y: 2)
    }
}
