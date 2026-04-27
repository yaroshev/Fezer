import SwiftUI
import MapKit
import CoreLocation
import UIKit

struct MapScreen: View {
    let user: User
    @Binding var selectedTab: Int
    /// When set (e.g. overlay presentation from Home), back uses this instead of `dismiss()`.
    var onDismiss: (() -> Void)? = nil
    /// When true, toolbar + bottom query/FAB row are provided by `HomeView`; map fills behind that chrome.
    var embeddedInHome: Bool = false

    @Environment(\.openURL) var openURL
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject private var tabManager: HomeTabManager
    @EnvironmentObject var profileStore: ProfileContextStore
    @EnvironmentObject var homeMapKitBridge: HomeMapKitBridge
    @EnvironmentObject private var mapUmbrellaListBridge: MapUmbrellaListBridge
    @EnvironmentObject var inventoryViewPresenter: InventoryViewPresenter

    @StateObject var homeLocationManager = HomeLocationManager()
    @State var loadedProjects: [Obj] = []
    @State var loadedSites: [Obj] = []
    @ObservedObject var searchViewModel: SearchViewModel
    @ObservedObject var orbViewModel: OrbViewModel
    @ObservedObject var projectDetailsChrome: ProjectDetailsMapChromeBridge

    @Binding var homeMapDisplayMode: HomeMapDisplayMode
    @Binding var mapFabExpanded: Bool

    @Binding var isSearchMode: Bool
    var isQueryFieldFocused: FocusState<Bool>.Binding
    /// Internal so `Map+Overlays` can align `MapFabExpandedMenuOverlay` with the keyboard-lifted FAB row.
    @State var keyboardBottomOverlap: CGFloat = 0
    @State private var showAssistAttachmentMenu = false

    @State var activeCreationSheet: CreationSheet? = nil
    @State var showPinsToolbar: Bool = false
    @State var showLayersDialog: Bool = false
    @State var showFilterSheet: Bool = false
    @State var isNavigatingToTasksList: Bool = false
    @State var taskToPush: TaskDetailed? = nil
    // Map pin workflow
    @State var draftCoordinate: CLLocationCoordinate2D? = nil
    @State var homePins: [HomeMapPin] = []
    @State var selectedHomePin: HomeMapPin? = nil
    @State var projectToPush: Obj? = nil
    @State var pendingInitialLocationText: String? = nil
    /// True while projects/sites are fetched and pins are resolved (many sequential/async lookups).
    @Binding var isLoadingMapPins: Bool

    @State var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    let geocoder = CLGeocoder()

    @Namespace private var homeMapSegmentNamespace
    private let homeMapSegmentToolbarHeight: CGFloat = 44
    /// Matches `WarehouseView` / `MyInventoryView` back control and embedded loading chip.
    private let mapToolbarControlSize: CGFloat = 44

    var isOverlayActive: Bool { mapFabExpanded }
    @Namespace var pinToCardNamespace

    private let homeFloatingControlsTopPadding: CGFloat = 4
    private let homeOrbToSearchBarGap: CGFloat = 8
    /// Matches `HomeView`’s `orbColumnHeight` / `OrbContainerView`’s `scorePillTopReserve` (58) so the map list does not run under the **Now|Map** / score row.
    private let homeEmbeddedMapListTopChrome: CGFloat = 58
    /// Extra air above the map query row when project details shows the PM stats bar so the pill row clears the four buttons (aligned with home’s bottom chrome feel).
    private var mapQueryBarTopPadding: CGFloat {
        if projectDetailsChrome.isProjectDetailsPresented, projectDetailsChrome.activeMode == .manager {
            return 10
        }
        return homeFloatingControlsTopPadding
    }

    private var showSearchOverlay: Bool {
        guard isSearchMode else { return false }
        let t = searchViewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count >= 2 || searchViewModel.isSearching || searchViewModel.hasSearched
    }
    init(
        user: User,
        selectedTab: Binding<Int>,
        onDismiss: (() -> Void)? = nil,
        searchViewModel: SearchViewModel,
        projectDetailsChrome: ProjectDetailsMapChromeBridge,
        orbViewModel: OrbViewModel,
        homeMapDisplayMode: Binding<HomeMapDisplayMode>,
        mapFabExpanded: Binding<Bool>,
        isSearchMode: Binding<Bool>,
        isQueryFieldFocused: FocusState<Bool>.Binding,
        isLoadingMapPins: Binding<Bool>,
        embeddedInHome: Bool = false
    ) {
        self.user = user
        self._selectedTab = selectedTab
        self.onDismiss = onDismiss
        self.embeddedInHome = embeddedInHome
        self.searchViewModel = searchViewModel
        self.projectDetailsChrome = projectDetailsChrome
        self.orbViewModel = orbViewModel
        self._homeMapDisplayMode = homeMapDisplayMode
        self._mapFabExpanded = mapFabExpanded
        self._isSearchMode = isSearchMode
        self.isQueryFieldFocused = isQueryFieldFocused
        self._isLoadingMapPins = isLoadingMapPins
    }

    var body: some View {
        NavigationStack {
            mapStackInNavigation
                .animation(.easeInOut(duration: 0.28), value: showSearchOverlay)
                .navigationBarBackButtonHidden(true)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbar {
                    if !embeddedInHome {
                        ToolbarItem(placement: .topBarLeading) {
                            mapBackButton
                        }
                        ToolbarItem(placement: .principal) {
                            homeMapToolbarPrincipal
                        }
                    }
                }
                .onChange(of: projectToPush) { _, new in
                    if new != nil {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            mapFabExpanded = false
                        }
                    }
                }
                .onChange(of: homeMapDisplayMode) { _, mode in
                    if mode == .list {
                        dismissMapQueryFocus()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            mapFabExpanded = false
                            selectedHomePin = nil
                        }
                    }
                }
                .navigationDestination(item: $projectToPush) { projectPushDestination($0) }
                .navigationDestination(item: $taskToPush) { task in
                    TaskDetailSheet(task: task)
                }
                .navigationDestination(isPresented: $isNavigatingToTasksList) {
                    TasksView()
                }
        }
        .environmentObject(projectDetailsChrome)
        .onAppear {
            mapUmbrellaListBridge.onAfterUmbrellaProjectInserted = {
                Task { await reloadMapData() }
            }
        }
        .onKeyboardBottomOverlap($keyboardBottomOverlap)
        .assistMessageAttachmentSheets(orbViewModel: orbViewModel, isPresentingMenu: $showAssistAttachmentMenu)
        .safeAreaInset(edge: .bottom, spacing: embeddedInHome ? 0 : homeOrbToSearchBarGap) {
            Group {
                if embeddedInHome {
                    Color.clear.frame(height: 0)
                } else {
                    mapBottomChrome
                }
            }
        }
        .sheet(item: $activeCreationSheet) { sheet in
            switch sheet {
            case .report:
                CreateReportFlowSheet()
            case .user:
                AddUserSheet(currentUser: user) { }
            default:
                EmptyView()
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            NavigationView { Text("Filters").navigationTitle("Filter") }
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Layers", isPresented: $showLayersDialog, titleVisibility: .visible) {
            Button("Standard") { /* hook for layer change */ }
            Button("Satellite") { /* hook for layer change */ }
            Button("Hybrid") { /* hook for layer change */ }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            homeLocationManager.requestAuthorizationIfNeeded()
            orbViewModel.onExecutiveOpenTask = { taskId in
                Task { await openTaskFromOrb(taskId) }
            }
            orbViewModel.onTeleportAction = { [weak orbViewModel] action in
                guard let _ = orbViewModel else { return }
                switch action {
                case .openTask(let taskId):
                    Task { await openTaskFromOrb(taskId) }
                case .openProject(let projectId):
                    Task { await openProjectFromOrb(projectId) }
                case .getDirections(let address):
                    if let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                       let url = URL(string: "maps://?daddr=\(encoded)") {
                        UIApplication.shared.open(url)
                    }
                case .viewTools:
                    break
                case .none:
                    break
                }
            }
        }
        .task(id: profileStore.activeProfile.id) {
            await reloadMapData()
        }
        .toolbar(taskToPush != nil ? .hidden : .visible, for: .tabBar)
    }

    // Split out of `body` so the type checker stays fast.
    private var mapStackInNavigation: some View {
        mapStackCore
    }

    @ViewBuilder
    private var mapStackCore: some View {
        ZStack(alignment: .top) {
            if homeMapDisplayMode == .map {
                ZStack(alignment: .bottomLeading) {
                    mapLayer
                        .ignoresSafeArea()
                    MapPinsToolbarView(isVisible: $showPinsToolbar)
                        .padding(.leading, 12)
                        .padding(.bottom, 140)
                        .zIndex(1500)
                }

                if isOverlayActive || selectedHomePin?.kind == .project || selectedHomePin?.kind == .site {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture {
                            dismissMapQueryFocus()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            mapFabExpanded = false
                            selectedHomePin = nil
                        }
                        }
                }
                quickPreviewOverlay
                    .zIndex(2500)
                projectCardOverlay
                    .zIndex(2500)
                draftTypeChooserOverlay
                mapFabExpandedMenuOverlay
            } else {
                Group {
                    if embeddedInHome {
                        MyProjectsView(embeddedInMap: true)
                            .safeAreaPadding(.top, homeEmbeddedMapListTopChrome)
                    } else {
                        MyProjectsView(embeddedInMap: false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            }

            if showSearchOverlay {
                SearchViewContent(
                    user: user,
                    layout: .homeOverlay,
                    viewModel: searchViewModel
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
                .zIndex(3000)
            }
        }
    }

    /// Map / List switcher in the nav bar (standalone map only). Loading is shown in the trailing map/list circle on Home when embedded.
    private var homeMapToolbarPrincipal: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                if isLoadingMapPins {
                    ProgressView()
                        .controlSize(.regular)
                        .tint(.blue)
                        .frame(width: mapToolbarControlSize, height: mapToolbarControlSize)
                        .accessibilityLabel("Loading map pins")
                }
                homeMapSegmentSwitcher
            }
            if homeMapDisplayMode == .map, homeMapKitBridge.isMapRotatedFromNorth {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    MapCompassButtonRepresentable(mapView: homeMapKitBridge.mapView)
                        .frame(width: MapCompassButtonRepresentable.sideLength, height: MapCompassButtonRepresentable.sideLength)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var homeMapSegmentSwitcher: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )

            Capsule(style: .continuous)
                .fill(Color.blue)
                .matchedGeometryEffect(id: homeMapDisplayMode, in: homeMapSegmentNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(HomeMapDisplayMode.allCases, id: \.self) { mode in
                    Button {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            homeMapDisplayMode = mode
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 14, weight: .medium))
                            Text(mode.rawValue)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(homeMapDisplayMode == mode ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: homeMapSegmentToolbarHeight - 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: mode, in: homeMapSegmentNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(width: 220, height: homeMapSegmentToolbarHeight)
    }

    @ViewBuilder
    private func projectPushDestination(_ projectObj: Obj) -> some View {
        if let p = Project(obj: projectObj) {
            ProjectDetailsView(project: p)
                .environmentObject(projectDetailsChrome)
        } else {
            LocationsView(
                projectId: projectObj.id,
                companyId: projectObj.orgId,
                projectName: projectObj.name,
                presentBlueprintMarkupInitially: false
            )
        }
    }

    private var mapBottomChrome: some View {
        VStack(alignment: .leading, spacing: 12) {
            FloatingSearchAssistControlsRow(
                isSearchMode: $isSearchMode,
                query: $searchViewModel.query,
                isQueryFieldFocused: isQueryFieldFocused,
                taskThreadComposer: orbViewModel.taskChatDetailVM,
                mapFabMenuExpanded: $mapFabExpanded,
                projectModeMenuExpanded: projectDetailsChrome.isProjectDetailsPresented ? $projectDetailsChrome.isModeMenuExpanded : nil,
                hideProjectFAB: projectDetailsChrome.isProjectDetailsPresented && projectDetailsChrome.mapFABIsHidden,
                projectQuickLayerChrome: projectDetailsChrome,
                onSubmitSearch: { initialQuery in
                    let q = (initialQuery ?? searchViewModel.query)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if q.count >= 2 {
                        searchViewModel.executeSearch(q)
                    }
                },
                onSubmitAssist: {
                    let text = searchViewModel.query
                    searchViewModel.query = ""
                    orbViewModel.requestAssistantOrbPanel()
                    orbViewModel.sendMessage(text)
                },
                onAssistFieldFocused: {
                    orbViewModel.requestAssistantOrbPanel()
                },
                onFABAction: {
                    if isSearchMode && isQueryFieldFocused.wrappedValue {
                        dismissMapQueryFocus()
                    } else if !isSearchMode && isQueryFieldFocused.wrappedValue {
                        showAssistAttachmentMenu = true
                    } else if projectDetailsChrome.isProjectDetailsPresented {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            projectDetailsChrome.isModeMenuExpanded.toggle()
                        }
                    } else if mapFabExpanded {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            mapFabExpanded = false
                        }
                    } else {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            mapFabExpanded = true
                        }
                    }
                }
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, mapQueryBarTopPadding)
        // Bottom inset matches `HomeView.homeFloatingBottomBarInset`.
        .padding(.bottom, 20 + keyboardBottomOverlap)
    }

    private var mapBackButton: some View {
        Button(action: {
            if let onDismiss { onDismiss() } else { dismiss() }
        }) {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(width: mapToolbarControlSize, height: mapToolbarControlSize)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func dismissMapQueryFocus() {
        isQueryFieldFocused.wrappedValue = false
        UIApplication.shared.dismissKeyboard()
    }

    private func openTaskFromOrb(_ taskId: UUID) async {
        guard let obj = try? await Store.shared.object(id: taskId),
              V2ObjectType(rawValue: obj.type) == .task else { return }
        let detailed = obj.asTaskDetailed()
        await MainActor.run { taskToPush = detailed }
    }

    private func openProjectFromOrb(_ projectId: UUID) async {
        guard let obj = try? await Store.shared.object(id: projectId),
              V2ObjectType(rawValue: obj.type) == .project else { return }
        await MainActor.run { projectToPush = obj }
    }
}
