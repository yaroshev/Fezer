import SwiftUI
import UIKit

struct HomeView: View {
    // MARK: - Input user
    let user: User
    /// Identity of this tab’s `HomeView` (for deep link / shared state on the shared `ScratchpadStore`).
    let homeTabId: UUID
    @Binding var showLocationsMap: Bool

    @ObservedObject var searchViewModel: SearchViewModel
    @ObservedObject var orbViewModel: OrbViewModel
    @ObservedObject var projectDetailsChrome: ProjectDetailsMapChromeBridge
    @Binding var homeMapDisplayMode: HomeMapDisplayMode
    @Binding var mapFabExpanded: Bool

    // MARK: - Environment objects
    @EnvironmentObject private var tabManager: HomeTabManager
    @EnvironmentObject private var profileStore: ProfileContextStore
    @EnvironmentObject private var tasksViewPresenter: TasksViewPresenter
    @EnvironmentObject private var inventoryViewPresenter: InventoryViewPresenter
    @EnvironmentObject private var scratchpadStore: ScratchpadStore

    // MARK: - Observed and State objects
    @ObservedObject private var gamification = GamificationManager.shared
    @ObservedObject private var questRouter = QuestActionRouter.shared
    @StateObject private var mapUmbrellaListBridge = MapUmbrellaListBridge()

    init(
        user: User,
        homeTabId: UUID,
        showLocationsMap: Binding<Bool>,
        searchViewModel: SearchViewModel,
        orbViewModel: OrbViewModel,
        projectDetailsChrome: ProjectDetailsMapChromeBridge,
        homeMapDisplayMode: Binding<HomeMapDisplayMode>,
        mapFabExpanded: Binding<Bool>
    ) {
        self.user = user
        self.homeTabId = homeTabId
        self._showLocationsMap = showLocationsMap
        self.searchViewModel = searchViewModel
        self.orbViewModel = orbViewModel
        self.projectDetailsChrome = projectDetailsChrome
        self._homeMapDisplayMode = homeMapDisplayMode
        self._mapFabExpanded = mapFabExpanded
    }

    @State private var showScoreSheet = false
    @State private var showSettingsSheet = false
    @State private var isSearchMode = false
    @State private var showProfileView = false
    @State private var showWorkspacePicker = false
    /// Pushes `CompanyProfileView` when **View company** is chosen (company umbrella only).
    @State private var companyNavigationDestination: Company?
    @FocusState private var isQueryFieldFocused: Bool
    @State private var keyboardBottomOverlap: CGFloat = 0
    @State private var showAssistAttachmentMenu = false
    @State private var showTaskChatAttachmentMenu = false
    /// Direct picker triggers fed from the FAB bubble menu (bypasses confirmationDialog).
    @State private var assistDirectPhotoTrigger = false
    @State private var assistDirectCameraTrigger = false
    @State private var assistDirectFileTrigger = false
    @State private var taskDirectPhotoTrigger = false
    @State private var taskDirectCameraTrigger = false
    @State private var taskDirectFileTrigger = false
    /// Tracks QueryBar's live rendered height so `homeBottomChromeClearance` stays accurate as the bar grows.
    @State private var queryBarMeasuredHeight: CGFloat = 56
    /// Measured height of the currently visible proposal/banner card (if any).
    @State private var proposalCardMeasuredHeight: CGFloat = 0
    @State private var mapPinsLoading = false
    @StateObject private var homeMapKitBridge = HomeMapKitBridge()
    @State private var showClipboard = false
    /// Which home body sits under the top chrome: **Plan** (action sheet), **Now** (orb + mic only), or **Map**.
    @State private var homeContentSurface: HomeSurfaceSegment = .now
    @State private var scratchpadFabExpanded = false
    @State private var scratchpadActiveLineId: UUID?
    @State private var scratchpadJumpFocusTo: UUID?
    @State private var confirmClearScratchpad = false
    @State private var showNoteShareSheet = false
    @State private var showNoteCollaboratorsSheet = false
    @State private var showNoteConvertSheet = false
    @State private var lineToConvert: ScratchpadLine?
    @State private var scratchpadSheetMessage: String?

    /// Presents the start-session card when the user taps **Start** on the action card.
    @State private var orbStartTaskSheet: OrbTaskSheetContext?
    @State private var orbSessionNote = ""
    @State private var orbSessionPhotos: [UIImage] = []
    @State private var orbSessionSubmitting = false
    @State private var orbEndTaskSheet: OrbTaskSheetContext?
    /// After ending the blocking session, open **Start** for this task (same flow as choosing Start while another task is active).
    @State private var orbPendingStartAfterEnd: OrbTaskSheetContext?
    @State private var orbEndWorkDone = ""
    @State private var orbEndChallenges = ""
    @State private var orbEndMarkComplete = false
    @State private var orbEndPhotos: [UIImage] = []
    @State private var orbEndDocuments: [WorkSessionEndDocument] = []
    @State private var orbEndSubmitting = false
    @State private var orbWorkSessionError: String?

    /// Inline field edit sheet state (tap a field on the proposal card → overwrite its value).
    @State private var editingProposalField: AIProposalField?
    @State private var editingProposalFieldDraft: String = ""

    // MARK: - Constants
    /// Padding above floating search/assist row.
    private let homeFloatingControlsTopPadding: CGFloat = 4
    /// Horizontal inset for the floating row; bottom uses `homeFloatingBottomBarInset`.
    private let homeFloatingEdgeInset: CGFloat = 20
    private let homeFloatingBottomBarInset: CGFloat = 20
    /// Gap between orb module bottom and top of floating pill row.
    private let homeOrbToSearchBarGap: CGFloat = 8
    private let homeFloatingControlsRowHeight: CGFloat = 56
    /// Keep the actionable AI proposal visible above the composer, with the card itself handling overflow.
    private let pillsOnlyHomeProposal = false

    private var mapQueryBarTopPadding: CGFloat {
        if projectDetailsChrome.isProjectDetailsPresented, projectDetailsChrome.activeMode == .manager {
            return 10
        }
        return homeFloatingControlsTopPadding
    }

    /// Vertical space to keep above the bottom floating chrome (gap + bar + padding).
    private var homeBottomChromeClearance: CGFloat {
        let barHeight: CGFloat = orbViewModel.isOrbTaskThreadComposerActive
            ? orbViewModel.taskChatDetailVM.taskThreadComposerBarMeasuredHeight
            : queryBarMeasuredHeight
        return homeOrbToSearchBarGap
            + homeFloatingControlsTopPadding
            + barHeight
            + homeFloatingBottomBarInset
    }

    /// Extra clearance for the chat area: includes the proposal / banner card height so
    /// chat messages never scroll behind the card.
    private var homeChatBottomClearance: CGFloat {
        let cardSpace = proposalCardMeasuredHeight > 0 ? proposalCardMeasuredHeight + 8 : 0
        return homeBottomChromeClearance + cardSpace
    }

    /// Map, Clipboard, and Plan all keep the orb column short; **Now** uses the full column for the mic orb.
    private var homeUsesCompactOrbColumn: Bool {
        showLocationsMap || showClipboard || homeContentSurface == .plan
    }

    private var showSearchOverlay: Bool {
        guard isSearchMode else { return false }
        let t = searchViewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count >= 2 || searchViewModel.isSearching || searchViewModel.hasSearched
    }

    private var scratchpadSyncStatusText: String? {
        if scratchpadStore.isSyncing { return "Syncing…" }
        if scratchpadStore.isPushPending { return "Saving…" }
        if let e = scratchpadStore.lastSyncError, !e.isEmpty { return e }
        if scratchpadStore.activePageIsDirty, scratchpadStore.activePageCanEdit { return "Unsaved changes" }
        return nil
    }

    var body: some View {
        homeLayeredChrome
            .overlay(alignment: .top) { XPToastOverlay() }
            .animation(.easeInOut(duration: 0.28), value: showLocationsMap)
            .animation(.easeInOut(duration: 0.28), value: showClipboard)
            .animation(.easeInOut(duration: 0.28), value: homeContentSurface)
            .animation(.easeOut(duration: 0.22), value: showWorkspacePicker)
            .onChange(of: orbEndTaskSheet) { _, new in
                if new == nil { orbPendingStartAfterEnd = nil }
            }
            .onChange(of: homeContentSurface) { _, v in
                showLocationsMap = (v == .map)
                if v == .map, showClipboard { showClipboard = false }
                if v != .map { UIApplication.shared.dismissKeyboard() }
            }
            .onChange(of: showLocationsMap) { _, show in
                if show {
                    if showClipboard { showClipboard = false }
                    if homeContentSurface != .map { homeContentSurface = .map }
                } else {
                    homeMapDisplayMode = .map
                    mapFabExpanded = false
                    if homeContentSurface == .map { homeContentSurface = .now }
                }
            }
            .onChange(of: showClipboard) { _, show in
                if show {
                    showLocationsMap = false
                    if homeContentSurface == .map { homeContentSurface = .now }
                    scratchpadStore.startLivePolling()
                } else {
                    scratchpadFabExpanded = false
                    scratchpadStore.stopLivePolling()
                    UIApplication.shared.dismissKeyboard()
                    if !showLocationsMap { homeContentSurface = .now }
                }
            }
            .onChange(of: scratchpadStore.pendingOpenClipboardForDeepLink) { _, on in
                guard on, homeTabId == tabManager.activeTabId else { return }
                showClipboard = true
                showLocationsMap = false
                scratchpadStore.acknowledgeDeepLinkOpenClipboard()
            }
            .onAppear {
                if showLocationsMap { homeContentSurface = .map }
                TaskWorkSessionStore.shared.publishFromDisk()
            }
            .onKeyboardBottomOverlap($keyboardBottomOverlap)
            .assistMessageAttachmentSheets(
                orbViewModel: orbViewModel,
                isPresentingMenu: $showAssistAttachmentMenu,
                directPhotoTrigger: $assistDirectPhotoTrigger,
                directCameraTrigger: $assistDirectCameraTrigger,
                directFileTrigger: $assistDirectFileTrigger
            )
            .taskChatOrbAttachmentSheets(
                orbViewModel: orbViewModel,
                isPresentingMenu: $showTaskChatAttachmentMenu,
                directPhotoTrigger: $taskDirectPhotoTrigger,
                directCameraTrigger: $taskDirectCameraTrigger,
                directFileTrigger: $taskDirectFileTrigger
            )
            .ignoresSafeArea(edges: .bottom)
            .animation(.easeInOut(duration: 0.28), value: showSearchOverlay)
            .modifier(HomePlanWizardSearchBarSyncModifier(
                orbViewModel: orbViewModel,
                searchViewModel: searchViewModel,
                isSearchMode: $isSearchMode
            ))
            .toolbarBackground(Color(.systemGroupedBackground), for: .navigationBar)
            .persistentSystemOverlays(.hidden)
            .sheet(isPresented: $showScoreSheet) {
                MyScoreLeaderboardsSheet()
                    .presentationDetents([.medium, .large])
            }
            .onChange(of: showScoreSheet) { _, isShown in
                // Quest GO buttons request an action then dismiss the sheet.
                // Pick up the pending request the moment the sheet closes.
                if !isShown { dispatchPendingQuestAction() }
            }
            .onAppear {
                // Backstop: if the user routed to a quest action from another sheet host
                // (Profile, CompanyDetail) and then navigated back to Home, dispatch now.
                dispatchPendingQuestAction()
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsView(user: user)
            }
            .navigationDestination(isPresented: $showProfileView) {
                ProfileView(user: user)
            }
            .navigationDestination(item: $companyNavigationDestination) { company in
                CompanyProfileView(company: company)
            }
            .alert(
                "Could not create company",
                isPresented: Binding(
                    get: { profileStore.companyActionError != nil },
                    set: { if !$0 { profileStore.companyActionError = nil } }
                )
            ) {
                Button("OK", role: .cancel) { profileStore.companyActionError = nil }
            } message: {
                if let msg = profileStore.companyActionError {
                    Text(msg)
                }
            }
            .alert(
                "Could not end session",
                isPresented: Binding(
                    get: { orbWorkSessionError != nil },
                    set: { if !$0 { orbWorkSessionError = nil } }
                )
            ) {
                Button("OK", role: .cancel) { orbWorkSessionError = nil }
            } message: {
                if let msg = orbWorkSessionError {
                    Text(msg)
                }
            }
            .confirmationDialog(
                "Clear this page?",
                isPresented: $confirmClearScratchpad,
                titleVisibility: .visible
            ) {
                Button("Clear page", role: .destructive) {
                    scratchpadStore.clearAll()
                    scratchpadActiveLineId = scratchpadStore.lines.first?.id
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Removes every line on the current page. Other pages stay as they are.")
            }
            .alert(
                "Clipboard",
                isPresented: Binding(
                    get: { scratchpadSheetMessage != nil },
                    set: { if !$0 { scratchpadSheetMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { scratchpadSheetMessage = nil }
            } message: {
                Text(scratchpadSheetMessage ?? "")
            }
            .task {
                await syncScratchpadWithWorkspace()
            }
            .onChange(of: profileStore.activeProfile) { _, _ in
                Task { await syncScratchpadWithWorkspace() }
            }
            .sheet(isPresented: $showNoteShareSheet) {
                if let noteId = scratchpadStore.activePageRemoteId {
                    NoteShareSheet(noteId: noteId, currentUserId: user.id)
                } else {
                    Text("This note is not on the server yet.").padding()
                }
            }
            .sheet(isPresented: $showNoteConvertSheet) {
                if let noteId = scratchpadStore.activePageRemoteId {
                    NoteConvertToTaskSheet(
                        noteId: noteId,
                        currentUserId: user.id,
                        defaultTitle: scratchpadStore.activePageTitleForEditing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? scratchpadStore.activePageDisplayTitle
                            : scratchpadStore.activePageTitleForEditing,
                        descriptionPreview: noteDescriptionPreviewForTask(),
                        onTaskCreated: { id in
                            tasksViewPresenter.presentTask(id: id)
                        }
                    )
                } else {
                    Text("This note is not on the server yet.").padding()
                }
            }
            .sheet(item: $lineToConvert) { line in
                LineConvertToTaskSheet(
                    line: line,
                    currentUserId: user.id,
                    onTaskCreated: { id in
                        tasksViewPresenter.presentTask(id: id)
                    }
                )
            }
            .sheet(item: $editingProposalField) { field in
                ProposalFieldEditSheet(
                    label: field.label,
                    draft: $editingProposalFieldDraft,
                    onSave: {
                        orbViewModel.editProposalField(label: field.label, newValue: editingProposalFieldDraft)
                        editingProposalField = nil
                    },
                    onCancel: {
                        editingProposalField = nil
                    }
                )
                .presentationDetents([.height(260)])
                .presentationDragIndicator(.visible)
            }
            .tracksTabTitle("Now", icon: "house.fill")
            .environmentObject(homeMapKitBridge)
    }

    /// Split out so the main `body` type-checks (large `ZStack` + long modifier chains).
    @ViewBuilder
    private var homeLayeredChrome: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                if showLocationsMap {
                    MapScreen(
                        user: user,
                        selectedTab: .constant(0),
                        onDismiss: { showLocationsMap = false },
                        searchViewModel: searchViewModel,
                        projectDetailsChrome: projectDetailsChrome,
                        orbViewModel: orbViewModel,
                        homeMapDisplayMode: $homeMapDisplayMode,
                        mapFabExpanded: $mapFabExpanded,
                        isSearchMode: $isSearchMode,
                        isQueryFieldFocused: $isQueryFieldFocused,
                        isLoadingMapPins: $mapPinsLoading,
                        embeddedInHome: true
                    )
                    .environmentObject(mapUmbrellaListBridge)
                }
                if homeContentSurface == .plan && !showClipboard {
                    ActionPlanScreen(
                        orbViewModel: orbViewModel,
                        actionEngine: orbViewModel.actionEngine,
                        user: user,
                        onActivateTask: { taskId in
                            // Mirrors `OrbContainerView`'s `onActivateTask` so the action plan ticker uses the same
                            // start / swap confirmation sheets as the orb.
                            if let activeId = TaskWorkSessionStore.shared.activeTaskId, activeId != taskId {
                                let blockingName = orbViewModel.orbOpenTasks.first(where: { $0.id == activeId })?.name ?? "Another task"
                                orbEndTaskSheet = OrbTaskSheetContext(
                                    id: activeId,
                                    name: blockingName,
                                    submissionNotifiesCreator: submissionNotifiesCreatorOnEnd(for: activeId),
                                    allowOptionalCompletionAttachments: allowOptionalCompletionAttachmentsOnEnd(for: activeId)
                                )
                                if let next = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }) {
                                    orbPendingStartAfterEnd = OrbTaskSheetContext(id: taskId, name: next.name)
                                }
                                return
                            }
                            guard let obj = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }) else { return }
                            orbStartTaskSheet = OrbTaskSheetContext(id: taskId, name: obj.name)
                        },
                        onStopWorkSession: { taskId in
                            let name = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId })?.name ?? "Task"
                            orbEndTaskSheet = OrbTaskSheetContext(
                                id: taskId,
                                name: name,
                                submissionNotifiesCreator: submissionNotifiesCreatorOnEnd(for: taskId),
                                allowOptionalCompletionAttachments: allowOptionalCompletionAttachmentsOnEnd(for: taskId)
                            )
                        },
                        onOpenTask: { id in tasksViewPresenter.presentTask(id: id) },
                        onOpenTasks: { tasksViewPresenter.present() },
                        onOpenInventory: { inventoryViewPresenter.present() },
                        onGetDirections: { address in
                            if let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                               let url = URL(string: "maps://?daddr=\(encoded)") {
                                UIApplication.shared.open(url)
                            }
                        },
                        topChromeInset: 56,
                        bottomChromeInset: homeBottomChromeClearance + keyboardBottomOverlap,
                        isActive: tabManager.activeTabId == homeTabId
                    )
                    .transition(.opacity)
                }
                if showClipboard {
                    ZStack {
                        HomeScratchpadView(
                            store: scratchpadStore,
                            topChromeInset: 56,
                            scrollBottomInset: homeBottomChromeClearance + keyboardBottomOverlap + 20,
                            isReadOnly: !scratchpadStore.activePageCanEdit,
                            syncStatusText: scratchpadSyncStatusText,
                            onConvertLineToTask: { line in
                                lineToConvert = line
                            },
                            onFocusedLineChange: { scratchpadActiveLineId = $0 },
                            jumpFocusTo: $scratchpadJumpFocusTo
                        )
                        // Siri-style edge glow while AI is structurising the active page.
                        ScratchpadEdgeGlowOverlay(isActive: scratchpadStore.isStructurisingActivePage)
                        if showClipboard && scratchpadFabExpanded {
                            Color.black.opacity(0.001)
                                .ignoresSafeArea()
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        scratchpadFabExpanded = false
                                    }
                                }
                        }
                        if showClipboard {
                            ClipboardFabMenuOverlay(
                                fabStackBottomInset: homeFloatingBottomBarInset + keyboardBottomOverlap,
                                isFabExpanded: $scratchpadFabExpanded,
                                onClearAll: { confirmClearScratchpad = true },
                                onShare: { openScratchpadShare() },
                                onStartPlan: { openScratchpadStartPlan() },
                                onStructurise: { runStructuriseOnActivePage() },
                                isReadOnly: !scratchpadStore.activePageCanEdit,
                                canShare: scratchpadStore.activePageCanShare,
                                isStructurising: scratchpadStore.isStructurisingActivePage,
                                canStructurise: activePageHasStructurisableContent
                            )
                        }
                    }
                }
            }
            .zIndex(0)

            GeometryReader { geo in
                let mainHeight = max(0, geo.size.height - homeChatBottomClearance)
                let orbColumnHeight = homeUsesCompactOrbColumn ? min(58, mainHeight) : mainHeight
                VStack(spacing: 0) {
                    OrbContainerView(
                        viewModel: orbViewModel,
                        user: user,
                        onShowMap: { homeContentSurface = .map },
                        onOpenTask: { taskId in tasksViewPresenter.presentTask(id: taskId) },
                        onActivateTask: { taskId in
                            if let activeId = TaskWorkSessionStore.shared.activeTaskId, activeId != taskId {
                                let blockingName = orbViewModel.orbOpenTasks.first(where: { $0.id == activeId })?.name ?? "Another task"
                                orbEndTaskSheet = OrbTaskSheetContext(
                                    id: activeId,
                                    name: blockingName,
                                    submissionNotifiesCreator: submissionNotifiesCreatorOnEnd(for: activeId),
                                    allowOptionalCompletionAttachments: allowOptionalCompletionAttachmentsOnEnd(for: activeId)
                                )
                                if let next = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }) {
                                    orbPendingStartAfterEnd = OrbTaskSheetContext(id: taskId, name: next.name)
                                }
                                return
                            }
                            guard let obj = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }) else { return }
                            orbStartTaskSheet = OrbTaskSheetContext(id: taskId, name: obj.name)
                        },
                        onStopWorkSession: { taskId in
                            let name = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId })?.name ?? "Task"
                            orbEndTaskSheet = OrbTaskSheetContext(
                                id: taskId,
                                name: name,
                                submissionNotifiesCreator: submissionNotifiesCreatorOnEnd(for: taskId),
                                allowOptionalCompletionAttachments: allowOptionalCompletionAttachmentsOnEnd(for: taskId)
                            )
                        },
                        onOpenTasks: { tasksViewPresenter.present() },
                        onOpenInventory: { inventoryViewPresenter.present() },
                        scorePoints: gamification.totalPoints,
                        scoreSnapshot: gamification.snapshot,
                        onScoreTap: { showScoreSheet = true },
                        homeContentSurface: $homeContentSurface,
                        homeMapListMode: $homeMapDisplayMode,
                        mapPinsLoading: mapPinsLoading,
                        mapExpandedUnderChrome: homeUsesCompactOrbColumn,
                        showClipboardSurface: $showClipboard,
                        onOpenScratchpadPeople: { openScratchpadPeople() },
                        showNoteCollaboratorsPopover: $showNoteCollaboratorsSheet,
                        onAddPeopleToSharedNote: { showNoteShareSheet = true },
                        onOrbSpeechTranscriptForQueryBar: { text in
                            guard !orbViewModel.isOrbTaskThreadComposerActive else { return }
                            guard !text.isEmpty else { return }
                            searchViewModel.query = text
                        },
                        onOrbSpeechDictationBegan: {
                            guard !orbViewModel.isOrbTaskThreadComposerActive else { return }
                            isSearchMode = false
                        },
                        isHomeTabActive: tabManager.activeTabId == homeTabId
                    )
                    .padding(.horizontal, homeFloatingEdgeInset)
                    .padding(.top, 0)
                    .padding(.bottom, keyboardBottomOverlap)
                    .frame(height: orbColumnHeight, alignment: .top)
                    .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                        .allowsHitTesting(homeContentSurface == .now && !showLocationsMap && !showClipboard)
                }
                .frame(width: geo.size.width, height: mainHeight, alignment: .top)
                .animation(.spring(response: 0.42, dampingFraction: 0.86), value: homeBottomChromeClearance)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(HomeOrbBackdropDismissKeyboardModifier(
                isActive: homeContentSurface == .now && !showLocationsMap && !showClipboard,
                onBackgroundTap: { dismissHomeQueryFocus() }
            ))
            .zIndex(1)

            if showSearchOverlay {
                SearchViewContent(
                    user: user,
                    layout: .homeOverlay,
                    viewModel: searchViewModel
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, homeBottomChromeClearance + keyboardBottomOverlap)
                .transition(.opacity)
                .zIndex(2)
            }

            homeActionProposalOverlay
                .zIndex(2)

            homeFloatingBottomBar
                .zIndex(3)

            if showWorkspacePicker {
                WorkspacePickerOverlay(
                    isPresented: $showWorkspacePicker,
                    profileStore: profileStore,
                    user: user,
                    totalPoints: gamification.totalPoints,
                    onScoreTap: {
                        showWorkspacePicker = false
                        showScoreSheet = true
                    },
                    onMyProfileTap: { showProfileView = true },
                    onViewCompany: {
                        if let c = profileStore.activeCompany {
                            companyNavigationDestination = c
                        }
                    },
                    onSignOut: {
                        Task { await AuthManager.shared.signOut() }
                    },
                    onOpenSettings: {
                        showSettingsSheet = true
                    },
                    onNewTab: {
                        tabManager.addTab()
                    }
                )
                .zIndex(10_000)
                .transition(.opacity)
            }

            if let ctx = orbStartTaskSheet {
                TaskSessionStartOverlay(
                    isPresented: Binding(
                        get: { orbStartTaskSheet != nil },
                        set: { if !$0 { orbStartTaskSheet = nil } }
                    ),
                    taskTitle: ctx.name,
                    workDescription: $orbSessionNote,
                    selectedPhotos: $orbSessionPhotos,
                    isSubmitting: $orbSessionSubmitting,
                    onStart: { startOrbSession(taskId: ctx.id) }
                )
                .zIndex(10_001)
                .transition(.opacity)
                .onAppear {
                    orbSessionNote = ""
                    orbSessionPhotos = []
                    orbSessionSubmitting = false
                }
            }

            if let endCtx = orbEndTaskSheet {
                TaskSessionEndOverlay(
                    isPresented: Binding(
                        get: { orbEndTaskSheet != nil },
                        set: { if !$0 { orbEndTaskSheet = nil } }
                    ),
                    taskTitle: endCtx.name,
                    workDone: $orbEndWorkDone,
                    challenges: $orbEndChallenges,
                    markTaskComplete: $orbEndMarkComplete,
                    selectedPhotos: $orbEndPhotos,
                    selectedDocuments: $orbEndDocuments,
                    isSubmitting: $orbEndSubmitting,
                    requirePhotoOnEnd: false,
                    submissionNotifiesCreator: endCtx.submissionNotifiesCreator,
                    allowOptionalCompletionAttachments: endCtx.allowOptionalCompletionAttachments,
                    onEnd: { endOrbSession(taskId: endCtx.id) }
                )
                .zIndex(10_001)
                .transition(.opacity)
                .onAppear {
                    orbEndWorkDone = ""
                    orbEndChallenges = ""
                    orbEndMarkComplete = false
                    orbEndPhotos = []
                    orbEndDocuments = []
                    orbEndSubmitting = false
                }
            }
        }
    }

    private var homeFloatingQueryBinding: Binding<String> {
        Binding(
            get: {
                if orbViewModel.isOrbTaskThreadComposerActive {
                    return orbViewModel.taskChatDetailVM.newCommentText
                }
                return searchViewModel.query
            },
            set: { newValue in
                if orbViewModel.isOrbTaskThreadComposerActive {
                    orbViewModel.taskChatDetailVM.newCommentText = newValue
                } else {
                    searchViewModel.query = newValue
                }
                // Drop the "Tell me what to change…" hint the moment the user starts typing so it doesn't linger.
                if !newValue.isEmpty, orbViewModel.composerTweakHint != nil {
                    orbViewModel.clearComposerTweakHint()
                }
            }
        )
    }

    private var homeActionProposalOverlayHitTesting: Bool {
        let pendingVisible: Bool = {
            guard let p = orbViewModel.pendingProposal else { return false }
            if pillsOnlyHomeProposal { return !p.pills.isEmpty }
            return true
        }()
        return pendingVisible || orbViewModel.lastCompletedProposal != nil
    }

    /// Proposal card layer stacked directly above the floating composer. Renders the current pending
    /// proposal, or a short-lived confirmation banner after approve/reject/fail.
    @ViewBuilder
    private var homeActionProposalOverlay: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            if let proposal = orbViewModel.pendingProposal, (!proposal.pills.isEmpty || !pillsOnlyHomeProposal) {
                HomeActionProposalCard(
                    proposal: proposal,
                    isBusy: orbViewModel.isExecutingProposal,
                    errorMessage: orbViewModel.proposalExecutionError,
                    assignee: orbViewModel.pendingProposalAssignee,
                    onApprove: { orbViewModel.approvePendingProposal() },
                    onReject: { orbViewModel.rejectPendingProposal() },
                    onTweak: {
                        isSearchMode = false
                        orbViewModel.beginTweakingProposal()
                        isQueryFieldFocused = true
                    },
                    onEditField: { field in
                        editingProposalFieldDraft = field.value
                        editingProposalField = field
                    },
                    pillsOnly: pillsOnlyHomeProposal
                )
                .overlay {
                    GeometryReader { g in
                        Color.clear.allowsHitTesting(false)
                            .onAppear { proposalCardMeasuredHeight = g.size.height }
                            .onChange(of: g.size.height) { _, h in proposalCardMeasuredHeight = h }
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .opacity
                ))
            } else if let completed = orbViewModel.lastCompletedProposal {
                HomeActionProposalCompletedBanner(proposal: completed) {
                    orbViewModel.dismissCompletedProposal()
                }
                .overlay {
                    GeometryReader { g in
                        Color.clear.allowsHitTesting(false)
                            .onAppear { proposalCardMeasuredHeight = g.size.height }
                            .onChange(of: g.size.height) { _, h in proposalCardMeasuredHeight = h }
                    }
                }
                .transition(.opacity)
            } else {
                Color.clear.frame(height: 0)
                    .onAppear { proposalCardMeasuredHeight = 0 }
            }
        }
        .padding(.horizontal, homeFloatingEdgeInset)
        .padding(.bottom, homeBottomChromeClearance + keyboardBottomOverlap + 4)
        .allowsHitTesting(homeActionProposalOverlayHitTesting)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: orbViewModel.pendingProposal)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: homeChatBottomClearance)
        .animation(.easeInOut(duration: 0.22), value: orbViewModel.lastCompletedProposal)
    }

    private var homeFloatingBottomBar: some View {
        FloatingSearchAssistControlsRow(
            isSearchMode: $isSearchMode,
            query: homeFloatingQueryBinding,
            isQueryFieldFocused: $isQueryFieldFocused,
            taskThreadComposer: orbViewModel.taskChatDetailVM,
            mapFabMenuExpanded: showLocationsMap
                ? $mapFabExpanded
                : (showClipboard ? $scratchpadFabExpanded : nil),
            scratchpadFabMenu: showClipboard,
            onScratchpadPlusNewPage: showClipboard ? { scratchpadNewPage() } : nil,
            projectModeMenuExpanded: showLocationsMap && projectDetailsChrome.isProjectDetailsPresented
                ? $projectDetailsChrome.isModeMenuExpanded : nil,
            hideProjectFAB: showLocationsMap && projectDetailsChrome.isProjectDetailsPresented && projectDetailsChrome.mapFABIsHidden,
            projectQuickLayerChrome: showLocationsMap ? projectDetailsChrome : nil,
            orbTaskThreadMode: orbViewModel.isOrbTaskThreadComposerActive,
            onSubmitSearch: { initialQuery in
                let q = (initialQuery ?? searchViewModel.query)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if q.count >= 2 {
                    searchViewModel.executeSearch(q)
                }
            },
            onSubmitAssist: {
                if orbViewModel.isOrbTaskThreadComposerActive,
                   let focused = orbViewModel.orbTaskChatFocusedTask
                {
                    let td = focused.asTaskDetailed()
                    Task { await orbViewModel.taskChatDetailVM.addComment(to: td) }
                } else {
                    let text = searchViewModel.query
                    searchViewModel.query = ""
                    orbViewModel.requestAssistantOrbPanel()
                    if orbViewModel.pendingProposal != nil {
                        orbViewModel.refinePendingProposal(text)
                    } else {
                        orbViewModel.sendMessage(text)
                    }
                }
            },
            onAssistFieldFocused: {
                if !orbViewModel.isOrbTaskThreadComposerActive {
                    orbViewModel.requestAssistantOrbPanel()
                }
            },
            onFABAction: {
                if showLocationsMap {
                    if isSearchMode && isQueryFieldFocused {
                        dismissHomeQueryFocus()
                    } else if !isSearchMode && isQueryFieldFocused {
                        if orbViewModel.isOrbTaskThreadComposerActive {
                            showTaskChatAttachmentMenu = true
                        } else {
                            showAssistAttachmentMenu = true
                        }
                    } else if projectDetailsChrome.isProjectDetailsPresented {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            projectDetailsChrome.isModeMenuExpanded.toggle()
                        }
                    } else if showLocationsMap && homeMapDisplayMode == .list {
                        if mapFabExpanded {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                mapFabExpanded = false
                            }
                        } else {
                            mapUmbrellaListBridge.requestCreateFromFAB()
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
                } else if showClipboard {
                    if isSearchMode && isQueryFieldFocused {
                        dismissHomeQueryFocus()
                    } else if !isSearchMode && isQueryFieldFocused {
                        if orbViewModel.isOrbTaskThreadComposerActive {
                            showTaskChatAttachmentMenu = true
                        } else {
                            showAssistAttachmentMenu = true
                        }
                    } else if scratchpadFabExpanded {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            scratchpadFabExpanded = false
                        }
                    }
                } else if isSearchMode && isQueryFieldFocused {
                    dismissHomeQueryFocus()
                } else if !isSearchMode && isQueryFieldFocused {
                    if orbViewModel.isOrbTaskThreadComposerActive {
                        showTaskChatAttachmentMenu = true
                    } else {
                        showAssistAttachmentMenu = true
                    }
                } else if orbViewModel.isOrbTaskThreadComposerActive {
                    showTaskChatAttachmentMenu = true
                } else {
                    tabManager.addTab()
                }
            },
            assistPlaceholderOverride: orbViewModel.composerTweakHint,
            homeProfileWorkspaceBinding: homeUsesCompactOrbColumn ? nil : $showWorkspacePicker,
            onHomeProfileTap: homeUsesCompactOrbColumn ? nil : {
                if profileStore.isCompanyProfile, let company = profileStore.activeCompany {
                    companyNavigationDestination = company
                } else {
                    showProfileView = true
                }
            },
            onBarHeightChange: { queryBarMeasuredHeight = $0 },
            onFABAttachPhoto: {
                if orbViewModel.isOrbTaskThreadComposerActive { taskDirectPhotoTrigger = true }
                else { assistDirectPhotoTrigger = true }
            },
            onFABAttachCamera: {
                if orbViewModel.isOrbTaskThreadComposerActive { taskDirectCameraTrigger = true }
                else { assistDirectCameraTrigger = true }
            },
            onFABAttachFile: {
                if orbViewModel.isOrbTaskThreadComposerActive { taskDirectFileTrigger = true }
                else { assistDirectFileTrigger = true }
            },
            assistPendingPhotos: orbViewModel.pendingPhotos,
            onRemoveAssistPendingPhoto: { orbViewModel.removePendingPhoto(at: $0) }
        )
        .padding(.horizontal, homeFloatingEdgeInset)
        .padding(.top, homeUsesCompactOrbColumn ? mapQueryBarTopPadding : homeFloatingControlsTopPadding)
        .padding(.bottom, homeFloatingBottomBarInset + keyboardBottomOverlap)
        .animation(.easeInOut(duration: 0.24), value: showLocationsMap)
        .animation(.easeInOut(duration: 0.24), value: showClipboard)
        .animation(.easeInOut(duration: 0.24), value: homeContentSurface)
    }

    // MARK: - Helpers

    private func syncScratchpadWithWorkspace() async {
        do {
            let orgId = try await profileStore.resolvedWorkspaceOrgId()
            await scratchpadStore.syncWithServer(userId: user.id, orgId: orgId)
        } catch {
            #if DEBUG
            print("HomeView: scratchpad sync skipped: \(error)")
            #endif
        }
    }

    private func openScratchpadPeople() {
        guard scratchpadStore.activePageRemoteId != nil else {
            scratchpadSheetMessage = "Sync this page first, then you can share it."
            return
        }
        showNoteCollaboratorsSheet = true
    }

    private func openScratchpadShare() {
        guard scratchpadStore.activePageRemoteId != nil else {
            scratchpadSheetMessage = "Sync this page first, then you can share it."
            return
        }
        guard scratchpadStore.activePageCanShare else {
            scratchpadSheetMessage = "Only the note owner can share this page."
            return
        }
        showNoteShareSheet = true
    }

    private func openScratchpadStartPlan() {
        guard scratchpadStore.activePageRemoteId != nil else {
            scratchpadSheetMessage = "Sync this page to your workspace first, then you can start a plan from it."
            return
        }
        showNoteConvertSheet = true
    }

    private func noteDescriptionPreviewForTask() -> String {
        scratchpadStore.lines.compactMap { line -> String? in
            guard line.listStyle != .todo else { return nil }
            let t = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }.joined(separator: "\n")
    }

    private func scratchpadNewPage() {
        guard scratchpadStore.activePageCanEdit else { return }
        scratchpadStore.newPage()
        scratchpadJumpFocusTo = scratchpadStore.lines.first?.id
        scratchpadActiveLineId = scratchpadStore.lines.first?.id
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    // MARK: - Structurise (AI)

    /// True when the active page has any non-empty line — Structurise needs something to chew on.
    private var activePageHasStructurisableContent: Bool {
        scratchpadStore.lines.contains {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// Snapshots the current page → calls Gemini → swaps in the structured result.
    /// Orb goes to `.waiting` and the screen edge glows while in flight; revert lives on the
    /// circular version-toggle button next to the people button (`OrbContainerView`).
    private func runStructuriseOnActivePage() {
        guard scratchpadStore.activePageCanEdit else { return }
        guard activePageHasStructurisableContent else {
            scratchpadSheetMessage = "Add some content to this page before Structurising."
            return
        }
        guard let pageId = pageIdForActivePage() else { return }
        guard !scratchpadStore.isStructurisingActivePage else { return }

        let snapshot = scratchpadStore.lines
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        scratchpadStore.setStructurising(pageId: pageId, true)
        let priorOrbState = orbViewModel.state
        orbViewModel.state = .waiting

        Task { @MainActor in
            defer {
                scratchpadStore.setStructurising(pageId: pageId, false)
                if orbViewModel.state == .waiting && !orbViewModel.isChatExpanded {
                    orbViewModel.state = (priorOrbState == .waiting) ? .idle : priorOrbState
                }
            }
            do {
                let structured = try await ScratchpadStructuriseService.shared.structurise(lines: snapshot)
                guard scratchpadStore.activePageCanEdit,
                      pageIdForActivePage() == pageId else {
                    // User switched pages while we were thinking — drop the result silently.
                    return
                }
                _ = scratchpadStore.applyStructuriseResult(structured)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                scratchpadStore.lastStructuriseError = error.localizedDescription
                scratchpadSheetMessage = error.localizedDescription
            }
        }
    }

    private func pageIdForActivePage() -> UUID? {
        let idx = scratchpadStore.activePageIndex
        guard scratchpadStore.pages.indices.contains(idx) else { return nil }
        return scratchpadStore.pages[idx].id
    }

    private func dismissHomeQueryFocus() {
        isQueryFieldFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    // MARK: - Quest action dispatch
    //
    // Translates a pending `QuestAction` (filed by tapping a "Go" button on a quest row)
    // into existing UI surfaces. Runs on the main actor; idempotent.
    private func dispatchPendingQuestAction() {
        guard let action = questRouter.consume() else { return }
        // Small delay so the score sheet's dismiss animation finishes cleanly before
        // we kick the next surface up — feels like one continuous gesture.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            switch action {
            case .openTasks, .startWorkSession, .attachProof, .addNote, .createTask:
                tasksViewPresenter.present()
            case .openInspections:
                inventoryViewPresenter.present()
            case .passive:
                break
            }
        }
    }

    private func startOrbSession(taskId: UUID) {
        orbSessionSubmitting = true
        let note = orbSessionNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = orbSessionPhotos
        Task {
            do {
                try await WorkSessionCoordinator.beginSession(
                    taskId: taskId,
                    workDescription: note,
                    photos: photos
                )
                await MainActor.run {
                    orbSessionSubmitting = false
                    orbStartTaskSheet = nil
                    orbSessionNote = ""
                    orbSessionPhotos = []
                    TaskWorkSessionStore.shared.publishFromDisk()
                }
                await orbViewModel.refreshContext()
            } catch {
                await MainActor.run {
                    orbSessionSubmitting = false
                    if case WorkSessionError.anotherTaskInProgress = error,
                       let activeId = TaskWorkSessionStore.shared.activeTaskId {
                        let blockingName = orbViewModel.orbOpenTasks.first(where: { $0.id == activeId })?.name ?? "Another task"
                        orbEndTaskSheet = OrbTaskSheetContext(
                            id: activeId,
                            name: blockingName,
                            submissionNotifiesCreator: submissionNotifiesCreatorOnEnd(for: activeId),
                            allowOptionalCompletionAttachments: allowOptionalCompletionAttachmentsOnEnd(for: activeId)
                        )
                        if let wanted = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }) {
                            orbPendingStartAfterEnd = OrbTaskSheetContext(id: taskId, name: wanted.name)
                        }
                    }
                }
            }
        }
    }

    private func endOrbSession(taskId: UUID) {
        orbEndSubmitting = true
        let done = orbEndWorkDone
        let challenges = orbEndChallenges
        let markComplete = orbEndMarkComplete
        let photos = orbEndPhotos
        let documents = orbEndDocuments
        Task {
            do {
                try await WorkSessionCoordinator.endSession(
                    taskId: taskId,
                    workDone: done,
                    challenges: challenges,
                    markTaskComplete: markComplete,
                    photos: photos,
                    documents: documents
                )
                await MainActor.run {
                    let nextStart = orbPendingStartAfterEnd
                    orbPendingStartAfterEnd = nil
                    orbEndTaskSheet = nil
                    orbEndWorkDone = ""
                    orbEndChallenges = ""
                    orbEndMarkComplete = false
                    orbEndPhotos = []
                    orbEndDocuments = []
                    orbEndSubmitting = false
                    TaskWorkSessionStore.shared.publishFromDisk()
                    if let next = nextStart {
                        orbStartTaskSheet = next
                    }
                }
                await orbViewModel.refreshContext()
            } catch {
                await MainActor.run {
                    orbEndSubmitting = false
                    orbWorkSessionError = error.localizedDescription
                }
                #if DEBUG
                print("[HomeView] endOrbSession: \(error.localizedDescription)")
                #endif
            }
        }
    }

    /// True when marking this task complete would send a **creator review** request (`completeTask` → notification to `createdBy`).
    private func submissionNotifiesCreatorOnEnd(for taskId: UUID) -> Bool {
        guard let obj = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }),
              let creator = obj.createdBy else { return false }
        return creator != user.id
    }

    /// True when the current user created the task — end-session UI may offer optional completion attachments.
    private func allowOptionalCompletionAttachmentsOnEnd(for taskId: UUID) -> Bool {
        guard let obj = orbViewModel.orbOpenTasks.first(where: { $0.id == taskId }),
              let creator = obj.createdBy else { return false }
        return creator == user.id
    }
}

/// Isolates plan-wizard search / action-card sync so `HomeView.body` type-checks.
private struct HomePlanWizardSearchBarSyncModifier: ViewModifier {
    @ObservedObject var orbViewModel: OrbViewModel
    @ObservedObject var searchViewModel: SearchViewModel
    @Binding var isSearchMode: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: orbViewModel.isOrbTaskThreadComposerActive) { _, active in
                if active { isSearchMode = false }
            }
            .onChange(of: orbViewModel.planWizardSearchQueryBarActive) { _, active in
                guard !orbViewModel.isOrbTaskThreadComposerActive else { return }
                isSearchMode = active
                if active {
                    orbViewModel.syncPlanWizardSearchCard(query: searchViewModel.query, results: searchViewModel.results)
                }
            }
            .onChange(of: searchViewModel.results) { _, results in
                orbViewModel.syncPlanWizardSearchCard(query: searchViewModel.query, results: results)
            }
            .onChange(of: searchViewModel.query) { _, q in
                orbViewModel.syncPlanWizardSearchCard(query: q, results: searchViewModel.results)
            }
    }
}

private struct OrbTaskSheetContext: Identifiable, Hashable {
    let id: UUID
    let name: String
    var submissionNotifiesCreator: Bool = false
    var allowOptionalCompletionAttachments: Bool = false
}

/// Tap empty space behind the orb to dismiss the home query field — only when not on the map layer.
private struct HomeOrbBackdropDismissKeyboardModifier: ViewModifier {
    var isActive: Bool
    var onBackgroundTap: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if isActive {
            content
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded { _ in onBackgroundTap() }
                )
        } else {
            content
        }
    }
}

// --- Preview ---
private struct HomeView_PreviewsHost: View {
    @State private var showMap = false
    @StateObject private var search = SearchViewModel()
    @StateObject private var chrome = ProjectDetailsMapChromeBridge(mapScoped: true)
    @State private var mode: HomeMapDisplayMode = .map
    @State private var mapFab = false

    var body: some View {
        NavigationStack {
            HomeView(
                user: User(
                    id: UUID(),
                    email: "user@example.com",
                    firstName: "John",
                    lastName: "Doe",
                    role: .user
                ),
                homeTabId: UUID(),
                showLocationsMap: $showMap,
                searchViewModel: search,
                orbViewModel: OrbViewModel(user: User(
                    id: UUID(),
                    email: "user@example.com",
                    firstName: "John",
                    lastName: "Doe",
                    role: .user
                )),
                projectDetailsChrome: chrome,
                homeMapDisplayMode: $mode,
                mapFabExpanded: $mapFab
            )
        }
        .environmentObject(HomeTabManager())
        .environmentObject(ProfileContextStore.shared)
        .environmentObject(TasksViewPresenter())
        .environmentObject(InventoryViewPresenter())
        .environmentObject(ScratchpadStore())
    }
}

#Preview {
    HomeView_PreviewsHost()
}
