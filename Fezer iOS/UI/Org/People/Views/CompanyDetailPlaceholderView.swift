import SwiftUI
import UIKit

/// Public + member company profile (v2 `api.org` + `meta`). Search and deep links use the same surface as people `ProfileView`.
struct CompanyProfileView: View {
    let companyId: UUID
    var initialCompany: Company? = nil
    var autoLoad: Bool = true
    var onUpdate: ((Company) -> Void)?
    var onDelete: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authManager = AuthManager.shared

    @EnvironmentObject private var searchViewModel: SearchViewModel
    @EnvironmentObject private var orbViewModel: OrbViewModel
    @EnvironmentObject private var tabManager: HomeTabManager
    @EnvironmentObject private var profileStore: ProfileContextStore
    @ObservedObject private var gamification = GamificationManager.shared
    @ObservedObject private var permissions = PermissionEngine.shared

    @State private var displayCompany: Company?
    @State private var isEditing = false
    @State private var editedName = ""
    @State private var displayName = ""
    @State private var editedStatement = ""
    @State private var editedAddress = ""
    @State private var editedPhone = ""
    @State private var editedWebsite = ""
    @State private var editedEmail = ""
    @State private var showDeleteConfirm = false
    @State private var saveError: String?
    @State private var selectedImage: UIImage?
    @State private var remoteImage: UIImage?
    @State private var isLoadingRemoteImage = false
    @State private var showingImageSource = false
    @State private var showingImagePicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingImage = false
    @State private var isLoading = true
    @State private var viewerIsMember = false
    @State private var viewerRole: OrgRole?
    @State private var showJoinSheet = false
    @State private var joinMessage = ""
    @State private var joinRequestSent = false
    @State private var isSendingJoin = false
    @State private var joinError: String?
    /// Read-only: About body can fold; while editing, fields stay visible.
    @State private var isAboutExpanded = false

    // MARK: - Home-aligned bottom query + FAB (same insets as `HomeView` when not on map)
    @State private var isSearchMode = false
    @FocusState private var isQueryFieldFocused: Bool
    @State private var keyboardBottomOverlap: CGFloat = 0
    @State private var showAssistAttachmentMenu = false
    @State private var showTaskChatAttachmentMenu = false
    @State private var showWorkspacePicker = false
    @State private var showProfileFromChrome = false
    @State private var companyNavigationFromChrome: Company?
    @State private var showScoreChromeSheet = false
    @State private var showSettingsChromeSheet = false

    /// Clients / Members / Contractors directory when viewing as a member.
    @State private var selectedPeopleDirectory: CompanyPeopleDirectory = .members
    @State private var directoryOrganizationMode: MembersOrganizationMode = .company
    @State private var directoryShowArchived: Bool = false

    @StateObject private var companyMembersFabBridge = CompanyMembersFABBridge()

    @State private var pendingAccessRequestCount = 0
    @State private var showPositionsDestination = false
    @State private var showJoinRequestsDestination = false
    @State private var inviteMemberFromToolbar = false
    /// Bumps on pull-to-refresh so embedded `CompanyMembersView` reloads (single outer `ScrollView`).
    @State private var peopleDirectoryRefreshNonce = 0

    @Environment(\.dismiss) private var dismiss

    @Namespace private var peopleDirectorySegmentNamespace
    private let peopleDirectorySegmentToolbarHeight: CGFloat = 44
    private let peopleDirectorySegmentOrder: [CompanyPeopleDirectory] = [.clients, .members, .contractors]
    /// Same diameter as clipboard / Organization back control (`scratchpadChromeBackButton`).
    private let companyProfileBackCircleSize: CGFloat = 44

    private let homeFloatingControlsTopPadding: CGFloat = 4
    private let homeFloatingEdgeInset: CGFloat = 20
    private let homeFloatingBottomBarInset: CGFloat = 20
    private let homeFloatingControlsRowHeight: CGFloat = 56

    private var canManageCompany: Bool {
        guard let r = viewerRole else { return false }
        return r == .owner || r == .admin
    }

    private var companyBottomChromeClearance: CGFloat {
        let barHeight: CGFloat = orbViewModel.isOrbTaskThreadComposerActive
            ? orbViewModel.taskChatDetailVM.taskThreadComposerBarMeasuredHeight
            : homeFloatingControlsRowHeight
        return homeFloatingControlsTopPadding + barHeight + homeFloatingBottomBarInset
    }

    private var companyChromeBottomPadding: CGFloat {
        companyBottomChromeClearance + keyboardBottomOverlap
    }

    private var companyShowSearchOverlay: Bool {
        guard isSearchMode else { return false }
        let t = searchViewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count >= 2 || searchViewModel.isSearching || searchViewModel.hasSearched
    }

    private var companyFloatingQueryBinding: Binding<String> {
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
            }
        )
    }

    private func dismissCompanyQueryFocus() {
        isQueryFieldFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    init(company: Company, onUpdate: ((Company) -> Void)? = nil, onDelete: (() -> Void)? = nil) {
        companyId = company.id
        initialCompany = company
        autoLoad = false
        self.onUpdate = onUpdate
        self.onDelete = onDelete
        _displayCompany = State(initialValue: company)
        _isLoading = State(initialValue: false)
    }

    init(companyId: UUID, initialCompany: Company? = nil, autoLoad: Bool = true, onUpdate: ((Company) -> Void)? = nil, onDelete: (() -> Void)? = nil) {
        self.companyId = companyId
        self.initialCompany = initialCompany
        self.autoLoad = autoLoad
        self.onUpdate = onUpdate
        self.onDelete = onDelete
        _displayCompany = State(initialValue: initialCompany)
        _isLoading = State(initialValue: initialCompany == nil)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.bottom, companyChromeBottomPadding)
                } else if let company = displayCompany {
                    detailContent(company)
                } else {
                    ContentUnavailableView("Company Not Found", systemImage: "building.2", description: Text("This company may have been deleted."))
                        .padding(.bottom, companyChromeBottomPadding)
                }
            }

            if let user = authManager.currentUser {
                if companyShowSearchOverlay {
                    SearchViewContent(
                        user: user,
                        layout: .homeOverlay,
                        viewModel: searchViewModel
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, companyChromeBottomPadding)
                    .transition(.opacity)
                    .zIndex(2)
                }

                if showWorkspacePicker {
                    WorkspacePickerOverlay(
                        isPresented: $showWorkspacePicker,
                        profileStore: profileStore,
                        user: user,
                        totalPoints: gamification.totalPoints,
                        onScoreTap: {
                            showWorkspacePicker = false
                            showScoreChromeSheet = true
                        },
                        onMyProfileTap: { showProfileFromChrome = true },
                        onViewCompany: {
                            if let c = profileStore.activeCompany {
                                if c.id == displayCompany?.id {
                                    showWorkspacePicker = false
                                } else {
                                    companyNavigationFromChrome = c
                                    showWorkspacePicker = false
                                }
                            }
                        },
                        onSignOut: {
                            Task { await authManager.signOut() }
                        },
                        onOpenSettings: {
                            showSettingsChromeSheet = true
                        },
                        onNewTab: {
                            tabManager.addTab()
                        }
                    )
                    .zIndex(10_000)
                    .transition(.opacity)
                }

                companyFloatingBottomChrome
                    .zIndex(3)
            }
        }
        .environment(\.companyMembersFABBridge, viewerIsMember ? companyMembersFabBridge : nil)
        .animation(.easeInOut(duration: 0.28), value: companyShowSearchOverlay)
        .onKeyboardBottomOverlap($keyboardBottomOverlap)
        .assistMessageAttachmentSheets(orbViewModel: orbViewModel, isPresentingMenu: $showAssistAttachmentMenu)
        .taskChatOrbAttachmentSheets(
            orbViewModel: orbViewModel,
            isPresentingMenu: $showTaskChatAttachmentMenu
        )
        .ignoresSafeArea(edges: .bottom)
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
        .navigationDestination(isPresented: $showProfileFromChrome) {
            Group {
                if let u = authManager.currentUser {
                    ProfileView(user: u)
                }
            }
        }
        .navigationDestination(item: $companyNavigationFromChrome) { company in
            CompanyProfileView(company: company)
        }
        .sheet(isPresented: $showScoreChromeSheet) {
            MyScoreLeaderboardsSheet()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSettingsChromeSheet) {
            Group {
                if let u = authManager.currentUser {
                    SettingsView(user: u)
                }
            }
        }
        .persistentSystemOverlays(.hidden)
        .task {
            if let preloaded = initialCompany, displayCompany == nil {
                displayCompany = preloaded
                syncEditorFields(from: preloaded)
                isLoading = false
            }
            await loadAccessState()
            await loadCompanySilently()
        }
        .task(id: displayCompany?.imageUrl) {
            await loadRemoteCompanyImageIfNeeded()
        }
        .onChange(of: selectedImage) { _, newImage in
            guard let newImage else { return }
            Task { await uploadCompanyImage(newImage) }
        }
        .onAppear {
            if let c = displayCompany {
                syncEditorFields(from: c)
            }
        }
        .confirmationDialog("Delete Company?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await deleteCompany() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone. All members will be removed.")
        }
        .alert("Save Failed", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            if let msg = saveError { Text(msg) }
        }
        .alert("Couldn’t send request", isPresented: Binding(
            get: { joinError != nil },
            set: { if !$0 { joinError = nil } }
        )) {
            Button("OK", role: .cancel) { joinError = nil }
        } message: {
            if let msg = joinError { Text(msg) }
        }
    }

    /// Bottom stack: search / assist row (and directory + when on company profile).
    private var companyFloatingBottomChrome: some View {
        VStack(spacing: 10) {
            FloatingSearchAssistControlsRow(
                isSearchMode: $isSearchMode,
                query: companyFloatingQueryBinding,
                isQueryFieldFocused: $isQueryFieldFocused,
                taskThreadComposer: orbViewModel.taskChatDetailVM,
                mapFabMenuExpanded: nil,
                projectModeMenuExpanded: nil,
                hideProjectFAB: false,
                projectQuickLayerChrome: nil,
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
                        orbViewModel.sendMessage(text)
                    }
                },
                onAssistFieldFocused: {
                    if !orbViewModel.isOrbTaskThreadComposerActive {
                        orbViewModel.requestAssistantOrbPanel()
                    }
                },
                onFABAction: {
                    if isSearchMode && isQueryFieldFocused {
                        dismissCompanyQueryFocus()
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
                homeProfileWorkspaceBinding: $showWorkspacePicker,
                onHomeProfileTap: {
                    if profileStore.isCompanyProfile, let company = profileStore.activeCompany {
                        if company.id == displayCompany?.id {
                            dismiss()
                        } else {
                            companyNavigationFromChrome = company
                        }
                    } else {
                        showProfileFromChrome = true
                    }
                }
            )
        }
        .padding(.horizontal, homeFloatingEdgeInset)
        .padding(.top, homeFloatingControlsTopPadding)
        .padding(.bottom, homeFloatingBottomBarInset + keyboardBottomOverlap)
    }

    /// Matches `scratchpadChromeBackButton` / `OrganizationView` back control: chevron in a filled circle (pre–iOS 26); on iOS 26+ the system bar control supplies the glass disk—avoid a second filled circle.
    private var companyProfileBackButton: some View {
        Button {
            if isEditing {
                isEditing = false
                if let c = displayCompany { syncEditorFields(from: c) }
            } else {
                dismiss()
            }
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(width: companyProfileBackCircleSize, height: companyProfileBackCircleSize)
                .companyProfileToolbarIconDisk()
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isEditing ? "Cancel" : "Back")
        .accessibilityHint(isEditing ? "Discards changes and stops editing" : "Goes back")
    }

    @ViewBuilder
    private func detailContent(_ company: Company) -> some View {
        Group {
            if viewerIsMember {
                ScrollView {
                    VStack(spacing: 0) {
                        if isEditing {
                            companyOverviewCard(company, useProfileCardChrome: false)
                                .padding(.bottom, 8)
                        }
                        peopleDirectorySwitcher
                            .padding(.horizontal, 16)
                            .padding(.top, isEditing ? 0 : 8)
                            .padding(.bottom, 10)
                            .frame(maxWidth: .infinity)
                        CompanyMembersView(
                            company: company,
                            directory: selectedPeopleDirectory,
                            isEmbedded: true,
                            extraBottomInset: companyChromeBottomPadding,
                            externalOrganizationMode: $directoryOrganizationMode,
                            externalShowArchived: $directoryShowArchived,
                            inviteFromToolbar: $inviteMemberFromToolbar,
                            parentPullRefreshNonce: peopleDirectoryRefreshNonce,
                            onMembersChanged: { Task { await loadCompanySilently() } }
                        ) {
                            EmptyView()
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.bottom, 8)
                }
                .scrollDismissesKeyboard(.interactively)
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        companyOverviewCard(company, useProfileCardChrome: true)
                        publicJoinSection
                    }
                    .padding(.bottom, 28 + companyChromeBottomPadding)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(ProfileDesign.pageBackground(colorScheme: colorScheme))
        .refreshable {
            await loadCompanySilently()
            await loadAccessState()
            await refreshPendingAccessRequests(for: company)
            if viewerIsMember {
                peopleDirectoryRefreshNonce &+= 1
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle(isEditing ? "Edit" : (displayCompany?.name ?? displayName))
        .navigationBarTitleDisplayMode(viewerIsMember && canManageCompany ? .inline : .large)
        .onChange(of: selectedPeopleDirectory) { _, new in
            if new == .members {
                Task { await refreshPendingAccessRequests(for: company) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                companyProfileBackButton
            }
            if viewerIsMember {
                ToolbarItem(placement: .primaryAction) {
                    if canManageCompany && isEditing {
                        Button("Save") {
                            Task { await saveChanges() }
                        }
                    } else {
                        Menu {
                            Button {
                                openPublicCompanyPage(for: company.id)
                            } label: {
                                Label("Public page", systemImage: "safari")
                            }
                            Divider()
                            if selectedPeopleDirectory == .members {
                                Button {
                                    showPositionsDestination = true
                                } label: {
                                    Label("Positions", systemImage: "person.badge.key")
                                }
                                if permissions.can(.orgManageMembers, in: .organization(id: company.id)) {
                                    Button {
                                        inviteMemberFromToolbar = true
                                    } label: {
                                        Label("Invite", systemImage: "envelope.badge.plus")
                                    }
                                    Button {
                                        showJoinRequestsDestination = true
                                    } label: {
                                        Label("Requests", systemImage: "person.badge.clock")
                                    }
                                }
                                Divider()
                            }
                            if selectedPeopleDirectory != .members {
                                Picker("Organize by", selection: $directoryOrganizationMode) {
                                    ForEach(MembersOrganizationMode.allCases, id: \.self) { mode in
                                        Label(mode.rawValue, systemImage: mode.icon).tag(mode)
                                    }
                                }
                            }
                            if selectedPeopleDirectory != .contractors {
                                if selectedPeopleDirectory != .members { Divider() }
                                Button {
                                    directoryShowArchived.toggle()
                                } label: {
                                    Label(
                                        directoryShowArchived ? "Hide Archived" : "Show Archived",
                                        systemImage: directoryShowArchived ? "eye.slash" : "archivebox"
                                    )
                                }
                            }
                            if selectedPeopleDirectory != .members,
                               permissions.can(.orgManageMembers, in: .organization(id: company.id)) {
                                Divider()
                                Button {
                                    inviteMemberFromToolbar = true
                                } label: {
                                    Label("Invite", systemImage: "envelope.badge.plus")
                                }
                                Button {
                                    showJoinRequestsDestination = true
                                } label: {
                                    Label("Requests", systemImage: "person.badge.clock")
                                }
                            }
                            if canManageCompany {
                                Divider()
                                Button { enterEditMode() } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                Button(role: .destructive) { showDeleteConfirm = true } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.primary)
                                .frame(width: companyProfileBackCircleSize, height: companyProfileBackCircleSize)
                                .companyProfileToolbarIconDisk()
                                .overlay(alignment: .topTrailing) {
                                    if pendingAccessRequestCount > 0,
                                       permissions.can(.orgManageMembers, in: .organization(id: company.id)) {
                                        Circle()
                                            .fill(Color.red)
                                            .frame(width: 7, height: 7)
                                            .offset(x: 2, y: -2)
                                    }
                                }
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Company menu")
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showPositionsDestination) {
            PositionsListView(company: company) {
                Task { await loadCompanySilently() }
            }
        }
        .navigationDestination(isPresented: $showJoinRequestsDestination) {
            JoinRequestsView(company: company)
                .onDisappear {
                    Task { await refreshPendingAccessRequests(for: company) }
                }
        }
        .sheet(isPresented: $showJoinSheet) {
            joinRequestSheet
        }
        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .confirmationDialog("Company Photo", isPresented: $showingImageSource) {
            Button("Camera") {
                imagePickerSourceType = .camera
                showingImagePicker = true
            }
            Button("Photo Library") {
                imagePickerSourceType = .photoLibrary
                showingImagePicker = true
            }
            if displayCompany?.imageUrl != nil || selectedImage != nil {
                Button("Remove Photo", role: .destructive) {
                    Task { await removeCompanyImage() }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Identity + statement + contact (single card)

    /// - Parameter useProfileCardChrome: Public (non-member) company pages use the elevated card; member / internal view uses a flat header on the page background.
    private func companyOverviewCard(_ company: Company, useProfileCardChrome: Bool = true) -> some View {
        let cardBody = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Group {
                    if viewerIsMember && canManageCompany {
                        editableAvatarButton
                    } else {
                        CompanyAvatarView(company: company, size: 72)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    if isEditing && canManageCompany {
                        TextField("Company name", text: $editedName)
                            .font(.title2.weight(.bold))
                        TextField("Statement", text: $editedStatement, axis: .vertical)
                            .lineLimit(3...8)
                            .font(.body)
                    } else {
                        Text(displayName)
                            .font(.title2.weight(.bold))
                        if let s = company.statement?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                            Text(s)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    OrgStatLabel(icon: "person.2", text: "\(displayCompany?.memberCount ?? 0) members")
                }
                Spacer(minLength: 0)
            }

            Divider()
                .padding(.top, 20)
                .padding(.bottom, 16)

            Group {
                if isEditing && canManageCompany {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Contact")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField("Address", text: $editedAddress)
                        TextField("Phone", text: $editedPhone)
                            .keyboardType(.phonePad)
                        TextField("Website", text: $editedWebsite)
                            .keyboardType(.URL)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                        TextField("Email", text: $editedEmail)
                            .keyboardType(.emailAddress)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                    }
                } else {
                    // `DisclosureGroup` animates intrinsic height so nothing is clipped mid-animation and rows below reflow smoothly (same pattern as `WhenContainer`).
                    DisclosureGroup(isExpanded: $isAboutExpanded) {
                        VStack(alignment: .leading, spacing: 12) {
                            companyDetailRow(
                                icon: "mappin.and.ellipse",
                                value: company.address,
                                actionTitle: "Maps",
                                accessibilityLabel: "Open address in Maps",
                                action: { openAddressInMaps($0) }
                            )
                            companyDetailRow(
                                icon: "phone.fill",
                                value: company.phone,
                                actionTitle: "Call",
                                accessibilityLabel: "Call phone number",
                                action: { callCompanyPhone($0) }
                            )
                            companyDetailRow(
                                icon: "globe",
                                value: company.website,
                                actionTitle: "Open",
                                accessibilityLabel: "Open website",
                                action: { openCompanyWebsite($0) }
                            )
                            companyDetailRow(
                                icon: "envelope.fill",
                                value: company.email,
                                actionTitle: "Mail",
                                accessibilityLabel: "Send email",
                                action: { mailCompany($0) }
                            )
                            if !hasContactDetails(company) {
                                Text("No contact details yet.")
                                    .font(.subheadline)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                    } label: {
                        HStack {
                            Text("About")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .tint(.secondary)
                    .onChange(of: isAboutExpanded) { _, _ in
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)

        return Group {
            if useProfileCardChrome {
                cardBody
                    .profileCardStyle()
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            } else {
                cardBody
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
        }
    }

    private var editableAvatarButton: some View {
        Button { showingImageSource = true } label: {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else if let remoteImage {
                        Image(uiImage: remoteImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else if isLoadingRemoteImage, let c = displayCompany {
                        CompanyAvatarView(company: c, size: 72)
                            .overlay(ProgressView().controlSize(.small))
                    } else if let c = displayCompany {
                        CompanyAvatarView(company: c, size: 72)
                    } else {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.blue.opacity(0.12))
                            .frame(width: 72, height: 72)
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if isUploadingImage {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.black.opacity(0.45))
                        .frame(width: 72, height: 72)
                        .overlay(ProgressView().tint(.white).controlSize(.small))
                }

                Image(systemName: "camera.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(4)
                    .background(Circle().fill(Color.accentColor))
                    .offset(x: 2, y: 2)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func companyDetailRow(
        icon: String,
        value: String?,
        actionTitle: String,
        accessibilityLabel: String,
        action: @escaping (String) -> Void
    ) -> some View {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
                Text(trimmed)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(actionTitle) { action(trimmed) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel(accessibilityLabel)
            }
        }
    }

    private func openAddressInMaps(_ address: String) {
        let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "http://maps.apple.com/?daddr=\(encoded)") else { return }
        UIApplication.shared.open(url)
    }

    private func callCompanyPhone(_ number: String) {
        let cleaned = number.replacingOccurrences(of: "[^0-9+]", with: "", options: .regularExpression)
        guard let url = URL(string: "tel://\(cleaned)") else { return }
        UIApplication.shared.open(url)
    }

    private func openCompanyWebsite(_ raw: String) {
        guard let url = Self.normalizedWebsiteURL(raw) else { return }
        UIApplication.shared.open(url)
    }

    /// Web URL for this org’s public profile (same base as task share links).
    private func openPublicCompanyPage(for companyId: UUID) {
        let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
        guard let url = URL(string: base)?.appendingPathComponent("companies").appendingPathComponent(companyId.uuidString) else { return }
        UIApplication.shared.open(url)
    }

    private func mailCompany(_ email: String) {
        guard let url = URL(string: "mailto:\(email)") else { return }
        UIApplication.shared.open(url)
    }

    /// Ensures a parseable `http(s)` URL for Safari (adds scheme when missing).
    private static func normalizedWebsiteURL(_ raw: String) -> URL? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        if let u = URL(string: t), u.scheme != nil, u.host != nil { return u }
        if t.hasPrefix("//"), let u = URL(string: "https:\(t)") { return u }
        let withScheme: String = {
            if t.lowercased().hasPrefix("http://") || t.lowercased().hasPrefix("https://") { return t }
            return "https://\(t)"
        }()
        return URL(string: withScheme)
    }

    private var peopleDirectorySwitcher: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1)

            Capsule(style: .continuous)
                .fill(Color.blue)
                .matchedGeometryEffect(id: selectedPeopleDirectory, in: peopleDirectorySegmentNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(peopleDirectorySegmentOrder, id: \.self) { segment in
                    Button {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            selectedPeopleDirectory = segment
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: segment.peopleDirectorySwitcherIcon)
                                .font(.system(size: 13, weight: .medium))
                            Text(segment.peopleDirectorySwitcherTitle)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }
                        .foregroundColor(selectedPeopleDirectory == segment ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: peopleDirectorySegmentToolbarHeight - 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: segment, in: peopleDirectorySegmentNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .frame(height: peopleDirectorySegmentToolbarHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Directory")
    }

    // MARK: - Join (non-member)

    private var publicJoinSection: some View {
        VStack(spacing: 12) {
            if authManager.currentUser != nil {
                Button {
                    joinMessage = ""
                    showJoinSheet = true
                } label: {
                    Label(joinRequestSent ? "Request sent" : "Request to join", systemImage: "person.badge.plus")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(joinRequestSent ? Color(.tertiarySystemFill) : Color.accentColor)
                        .foregroundStyle(joinRequestSent ? Color.secondary : Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(joinRequestSent)
            } else {
                Text("Sign in to request joining this company.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var joinRequestSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Optional message", text: $joinMessage, axis: .vertical)
                        .lineLimit(3...6)
                } footer: {
                    Text("An admin can approve your access. You’ll be notified when they respond.")
                }
            }
            .navigationTitle("Join company")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showJoinSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        Task { await submitJoinRequest() }
                    }
                    .disabled(isSendingJoin)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Data

    private func refreshPendingAccessRequests(for company: Company) async {
        guard viewerIsMember,
              permissions.can(.orgManageMembers, in: .organization(id: company.id)) else {
            pendingAccessRequestCount = 0
            return
        }
        do {
            let reqs = try await Store.shared.fetchAccessRequests(orgId: company.id)
            pendingAccessRequestCount = reqs.count
        } catch {
            pendingAccessRequestCount = 0
        }
    }

    private func loadAccessState() async {
        guard let uid = authManager.currentUser?.id else {
            viewerIsMember = false
            viewerRole = nil
            return
        }
        do {
            let isMem = try await Store.shared.hasMembership(orgId: companyId, userId: uid)
            viewerIsMember = isMem
            if isMem {
                let members = try await Store.shared.members(orgId: companyId)
                viewerRole = members.first { $0.userId == uid }?.role
            } else {
                viewerRole = nil
            }
        } catch {
            viewerIsMember = false
            viewerRole = nil
        }
    }

    private func enterEditMode() {
        isEditing = true
        if let c = displayCompany {
            syncEditorFields(from: c)
        }
    }

    private func syncEditorFields(from c: Company) {
        editedName = c.name
        displayName = c.name
        editedStatement = c.statement ?? ""
        editedAddress = c.address ?? ""
        editedPhone = c.phone ?? ""
        editedWebsite = c.website ?? ""
        editedEmail = c.email ?? ""
    }

    private func loadCompanySilently() async {
        let showSpinner = displayCompany == nil
        if showSpinner { isLoading = true }
        do {
            if let fetched = try await CompanySupabaseService.shared.fetchCompany(id: companyId) {
                displayCompany = fetched
                if !isEditing { syncEditorFields(from: fetched) }
                onUpdate?(fetched)
            }
        } catch {
            if showSpinner { saveError = "Failed to load company: \(error.localizedDescription)" }
        }
        if showSpinner { isLoading = false }
        if let c = displayCompany {
            await refreshPendingAccessRequests(for: c)
        }
    }

    private func loadRemoteCompanyImageIfNeeded() async {
        guard selectedImage == nil else { return }
        guard let urlString = displayCompany?.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else {
            isLoadingRemoteImage = false
            remoteImage = nil
            return
        }
        remoteImage = nil
        isLoadingRemoteImage = true
        defer { isLoadingRemoteImage = false }
        let img = await CompanySupabaseService.shared.loadCompanyImage(from: urlString)
        remoteImage = img
    }

    private func uploadCompanyImage(_ image: UIImage) async {
        guard var c = displayCompany else { return }
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            let url = try await CompanySupabaseService.shared.uploadCompanyImage(image, for: c.id)
            c.imageUrl = url + "?t=\(Int(Date().timeIntervalSince1970))"
            displayCompany = c
            remoteImage = image
            onUpdate?(c)
        } catch {
            saveError = "Failed to upload image: \(error.localizedDescription)"
            selectedImage = nil
        }
    }

    private func removeCompanyImage() async {
        guard var c = displayCompany else { return }
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            try await CompanySupabaseService.shared.deleteCompanyImage(for: c.id)
            selectedImage = nil
            remoteImage = nil
            c.imageUrl = nil
            displayCompany = c
            onUpdate?(c)
        } catch {
            saveError = "Failed to remove image: \(error.localizedDescription)"
        }
    }

    private func saveChanges() async {
        guard var c = displayCompany else { return }
        let nameTrim = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nameTrim.isEmpty else {
            saveError = "Name can’t be empty."
            return
        }
        c.name = nameTrim
        c.statement = editedStatement.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.address = editedAddress.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.phone = editedPhone.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.website = editedWebsite.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.email = editedEmail.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.updatedAt = Date()
        do {
            try await CompanySupabaseService.shared.updateCompany(c)
            displayCompany = c
            displayName = nameTrim
            isEditing = false
            onUpdate?(c)
        } catch {
            let msg = error.localizedDescription
            saveError = (msg.contains("duplicate") || msg.contains("companies_name_key"))
                ? "A company with this name already exists."
                : msg
        }
    }

    private func deleteCompany() async {
        do {
            try await CompanySupabaseService.shared.deleteCompany(id: companyId)
            dismiss()
            onDelete?()
        } catch {}
    }

    private func hasContactDetails(_ c: Company) -> Bool {
        let parts = [c.address, c.phone, c.website, c.email]
        return parts.contains { ($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
    }

    private func submitJoinRequest() async {
        isSendingJoin = true
        defer { isSendingJoin = false }
        do {
            _ = try await Store.shared.requestOrgMembership(
                orgId: companyId,
                message: joinMessage.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            joinRequestSent = true
            showJoinSheet = false
        } catch {
            joinError = error.localizedDescription
        }
    }

}

private extension View {
    /// Filled disk behind custom toolbar icons; on iOS 26+ the navigation bar already applies Liquid Glass, so a second `Circle` fill looks like a nested circle.
    @ViewBuilder
    func companyProfileToolbarIconDisk() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            self.background(Circle().fill(Color(.secondarySystemGroupedBackground)))
        }
    }
}

private extension CompanyPeopleDirectory {
    var peopleDirectorySwitcherTitle: String {
        switch self {
        case .clients: return "Clients"
        case .members: return "Members"
        case .contractors: return "Contractors"
        }
    }

    var peopleDirectorySwitcherIcon: String {
        switch self {
        case .clients: return "person.crop.circle"
        case .members: return "person.3.fill"
        case .contractors: return "building.2.fill"
        }
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

/// Previous navigation symbol — same view as `CompanyProfileView`.
typealias CompanyDetailPlaceholderView = CompanyProfileView
