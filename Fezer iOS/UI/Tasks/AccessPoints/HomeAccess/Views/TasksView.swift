import SwiftUI

// MARK: - LEGACY — global task list (Now / Next)
// Still shipped for non-notification entry points. Push / notification task opens use `OrbViewModel.handleDeliveredTaskDeepLink` instead.
// MARK: - Home Access: Tasks View (Inventory-architecture)
struct TasksView: View {
    var onDismiss: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @EnvironmentObject private var tasksViewPresenter: TasksViewPresenter

    @StateObject private var viewModel = TasksScreenViewModel()
    @StateObject private var filterState = TaskFilterState()
    @State private var projects: [Obj] = []
    @StateObject private var participantsCache = TaskListParticipantsCache()

    private let organizer = TaskOrganizer.shared
    private let taskChildRowInsets = EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 16)
    /// Matches inset-grouped section width (~20pt from screen edges on phone).
    private let tasksListHorizontalContentInset: CGFloat = 20
    /// Bottom scroll padding while the bulk-action pill is in the safe-area inset (pill height + bar padding).
    private var selectionBottomBarClearance: CGFloat { 76 }
    @State private var companies: [Company] = []

    @State private var selectedTab: TaskNowNextTab = .now

    // MARK: Selection (bulk)
    @State private var selectedTaskIds: Set<UUID> = []
    @State private var lastTappedIdForRange: UUID?
    private var isSelecting: Bool { !selectedTaskIds.isEmpty }

    // MARK: Collapsed sections
    @State private var collapsedSectionKeys: Set<String> = []
    /// Collapsed priority buckets inside a section (`sectionKey::prio::urgent` etc.)
    @State private var collapsedPrioritySubkeys: Set<String> = []
    @State private var collapsedOwnershipSubkeys: Set<String> = []

    // MARK: Bulk action state
    @State private var showDeleteConfirm = false

    // MARK: Sheets
    @State private var taskToEdit: TaskDetailed?
    @State private var showingFilter = false
    @State private var showBulkCreate = false
    @State private var showImport = false
    @State private var showStats = false

    // MARK: Navigation
    @State private var navigatingTask: TaskDetailed?
    /// `TasksViewPresenter.presentTask` while this overlay is showing (e.g. scratchpad → task). Push/notification uses Plan, not this.
    @State private var openParticipantPermissionsWhenShowingDetail = false
    @State private var showArchive = false

    // MARK: Plus FAB state
    @State private var isPlusPressed = false
    @State private var didPressHaptic = false
    @State private var didTriggerBulkAdd = false

    @Namespace private var tabNamespace
    private let toolbarControlSize: CGFloat = 44

    // MARK: - Derived data

    private var tabFilteredTasks: [TaskDetailed] {
        let all = viewModel.filtered(with: filterState)
        switch selectedTab {
        case .now:
            return TaskNowNextFilter.nowTasks(all)
        case .next:
            return TaskNowNextFilter.nextTasks(all)
        }
    }

    private var participantCounts: [UUID: Int] {
        participantsCache.avatarsByTaskId.mapValues(\.count)
    }

    private var groups: [TaskGroup] {
        organizer.organize(tabFilteredTasks, by: filterState.organizationMode, currentUserId: AuthManager.shared.currentUser?.id, participantCounts: participantCounts)
    }

    private var visibleTasksForSelection: [TaskDetailed] {
        groups.flatMap(\.tasks)
    }

    private var animationKeyForGroups: String {
        groups.map { "\($0.id):\($0.tasks.count)" }.joined(separator: "|")
    }

    private var taskIdsSignature: String {
        tabFilteredTasks.map(\.id.uuidString).sorted().joined(separator: "|")
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground), for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { backButton }
            ToolbarItem(placement: .principal) { tabSwitcher }
            ToolbarItem(placement: .navigationBarTrailing) {
                if !isSelecting { trailingMenu }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBarContent }
        .onChange(of: selectedTab) { _, _ in
            exitSelectionMode()
            filterState.searchText = ""
        }
        .onChange(of: filterState.searchText) { _, _ in
            if isSelecting { exitSelectionMode() }
        }
        .sheet(isPresented: $showingFilter) {
            TaskOrganizationFilterSheet(filterState: filterState)
        }
        .sheet(item: $taskToEdit, content: editTaskSheet)
        .navigationDestination(item: $navigatingTask) { task in
            TaskDetailSheet(
                task: task,
                onTaskUpdate: reloadTasks,
                showsModalDismissButton: false,
                openParticipantPermissionsOnAppear: openParticipantPermissionsWhenShowingDetail
            )
        }
        .fullScreenCover(isPresented: $showArchive, content: archiveCover)
        .sheet(isPresented: $showBulkCreate) {
            BulkCreateTasksSheet(
                initialStatus: selectedTab == .now ? .active : .upcoming,
                onCreate: { config in
                    Task { await bulkCreateTasks(config) }
                }
            )
        }
        .sheet(isPresented: $showImport) {
            ImportTasksSheet(
                initialStatus: selectedTab == .now ? .active : .upcoming,
                onImport: { group in
                    Task { await importParsedTasks(group) }
                }
            )
        }
        .sheet(isPresented: $showStats) {
            NavigationStack { TaskStatsView(viewModel: viewModel, filterState: filterState) }
        }
        .confirmationDialog(
            "Delete \(selectedTaskIds.count) task\(selectedTaskIds.count == 1 ? "" : "s")?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { Task { await performBulkDelete() } }
            Button("Cancel", role: .cancel) { }
        } message: { Text("This action cannot be undone.") }
        .onAppear {
            Task {
                await viewModel.load()
                if projects.isEmpty { projects = (try? await Store.shared.projects()) ?? [] }
                if TaskManagerService.shared.taskCategories.isEmpty { await TaskManagerService.shared.loadTaskCategories() }
                if companies.isEmpty {
                    companies = (try? await CompanySupabaseService.shared.fetchMyCompanies()) ?? []
                }
                await participantsCache.prefetch(for: tabFilteredTasks)
                consumePendingTask()
            }
        }
        .onChange(of: tasksViewPresenter.pendingTaskId) { _, _ in
            consumePendingTask()
        }
        .refreshable {
            participantsCache.clear()
            await viewModel.load(force: true)
            await participantsCache.prefetch(for: tabFilteredTasks)
        }
        .onChange(of: taskIdsSignature) { _, _ in
            Task { await participantsCache.prefetch(for: tabFilteredTasks) }
        }
        .onChange(of: filterState.organizationMode) { _, _ in
            collapsedPrioritySubkeys = []
            collapsedOwnershipSubkeys = []
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
            Task {
                await viewModel.load(force: true)
                await participantsCache.prefetch(for: tabFilteredTasks)
            }
        }
    }
}

private extension TasksView {
    func reloadTasks() {
        Task { await viewModel.load(force: true) }
    }

    func openTaskFromList(_ task: TaskDetailed) {
        openParticipantPermissionsWhenShowingDetail = false
        navigatingTask = task
    }

    func consumePendingTask() {
        guard let taskId = tasksViewPresenter.pendingTaskId else { return }
        tasksViewPresenter.pendingTaskId = nil
        let openPerms = tasksViewPresenter.consumeOpenParticipantPermissionsForNextDetail()
        Task {
            guard let obj = try? await Store.shared.object(id: taskId),
                  obj.type == V2ObjectType.task.rawValue else { return }
            await MainActor.run {
                openParticipantPermissionsWhenShowingDetail = openPerms
                navigatingTask = obj.asTaskDetailed()
            }
        }
    }

    func editTaskSheet(task: TaskDetailed) -> some View {
        NavigationStack {
            TaskDetailSheet(task: task, onTaskUpdate: reloadTasks)
        }
    }

    func archiveCover() -> some View {
        NavigationStack {
            TaskArchiveView(
                viewModel: viewModel,
                onTaskUpdate: reloadTasks,
                isShared: isShared
            )
        }
    }
}

// MARK: - Main Content
private extension TasksView {
    @ViewBuilder
    var content: some View {
        switch selectedTab {
        case .now:
            List {
                listBody
            }
            .listStyle(.insetGrouped)
            .contentMargins(.horizontal, tasksListHorizontalContentInset, for: .scrollContent)
            .contentMargins(.bottom, isSelecting ? selectionBottomBarClearance : 80, for: .scrollContent)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))

        case .next:
            TaskCalendarView(
                tasks: viewModel.allScheduledTasks,
                onTaskTap: { task in openTaskFromList(task) },
                onTaskUpdate: { Task { await viewModel.load(force: true) } }
            )
        }
    }

    private var listPhase: String {
        if viewModel.isLoading && tabFilteredTasks.isEmpty { return "loading" }
        if tabFilteredTasks.isEmpty { return "empty" }
        return "content"
    }

    @ViewBuilder
    private var listBody: some View {
        Group {
            if viewModel.isLoading && tabFilteredTasks.isEmpty {
                loadingRow
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if tabFilteredTasks.isEmpty {
                emptyStateRow
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else {
                taskListContent
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: listPhase)
    }

    private var loadingRow: some View {
        ProgressView()
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 60)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color(.systemGroupedBackground))
    }

    private var emptyStateRow: some View {
        emptyStateView
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private var taskListContent: some View {
        if isSelecting {
            InventorySelectionHeader(
                selectedCount: selectedTaskIds.count,
                totalCount: tabFilteredTasks.count,
                onToggleAll: { toggleSelectAll() }
            )
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color(.systemGroupedBackground))
        }

        if filterState.hasActiveFilters {
            activeFiltersChip
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color(.systemGroupedBackground))
        }

        clusterSections()
            .animation(.easeInOut(duration: 0.22), value: animationKeyForGroups)
    }

    private func taskSectionKey(for group: TaskGroup) -> String {
        "\(filterState.organizationMode.rawValue)::\(group.id)"
    }

    /// One grouped `Section` container per inventory-style cluster (expanded vs collapsed runs), matching `MyToolsView`.
    private func clusterSections() -> some View {
        let keys = groups.map(taskSectionKey(for:))
        return ForEach(buildSectionClusters(keys: keys, collapsedKeys: collapsedSectionKeys)) { cluster in
            Section {
                ForEach(cluster.groupIndices, id: \.self) { gi in
                    sectionBody(for: groups[gi], sectionKey: keys[gi])
                }
            }
        }
    }

    @ViewBuilder
    private func sectionBody(for group: TaskGroup, sectionKey: String) -> some View {
        let ids = Set(group.tasks.map(\.id))
        CollapsibleSectionHeader(
            title: group.displayName,
            count: group.count,
            systemImage: group.icon ?? "folder",
            tint: group.tint ?? .accentColor,
            isCollapsed: collapsedSectionKeys.contains(sectionKey),
            onToggle: {
                withAnimation(.snappy(duration: 0.25)) {
                    if collapsedSectionKeys.contains(sectionKey) {
                        collapsedSectionKeys.remove(sectionKey)
                    } else {
                        collapsedSectionKeys.insert(sectionKey)
                    }
                }
            },
            sectionIds: isSelecting ? ids : nil,
            onSelectSection: isSelecting ? {
                selectedTaskIds.formUnion(ids)
            } : nil,
            onDeselectSection: isSelecting ? {
                selectedTaskIds.subtract(ids)
            } : nil
        )

        if !collapsedSectionKeys.contains(sectionKey) {
            if filterState.organizationMode == .priority {
                ForEach(group.tasks) { task in
                    taskRow(for: task)
                }
            } else {
                prioritySubsectionedTasks(group.tasks, sectionKey: sectionKey)
            }
        }
    }

    /// Collapsible Extreme / Urgent / High / Medium / Low buckets under each main section (any organize mode except “by priority”, where the section already is the priority).
    @ViewBuilder
    private func prioritySubsectionedTasks(_ tasks: [TaskDetailed], sectionKey: String) -> some View {
        prioritySubsectionBucket(tasks, sectionKey, .extreme)
        prioritySubsectionBucket(tasks, sectionKey, .urgent)
        prioritySubsectionBucket(tasks, sectionKey, .high)
        prioritySubsectionBucket(tasks, sectionKey, .medium)
        prioritySubsectionBucket(tasks, sectionKey, .low)
    }

    @ViewBuilder
    private func prioritySubsectionBucket(_ tasks: [TaskDetailed], _ sectionKey: String, _ priority: FezerTaskPriority) -> some View {
        let bucket = tasks.filter { $0.priority == priority }.sorted(by: organizer.taskSort)
        if !bucket.isEmpty {
            let subKey = "\(sectionKey)::prio::\(priority.rawValue)"
            let ids = Set(bucket.map(\.id))
            TaskPriorityCollapsibleSubheader(
                title: priority.displayName,
                count: bucket.count,
                priority: priority,
                isCollapsed: collapsedPrioritySubkeys.contains(subKey),
                onToggle: {
                    withAnimation(.snappy(duration: 0.25)) {
                        if collapsedPrioritySubkeys.contains(subKey) {
                            collapsedPrioritySubkeys.remove(subKey)
                        } else {
                            collapsedPrioritySubkeys.insert(subKey)
                        }
                    }
                },
                bucketIds: isSelecting ? ids : nil,
                onSelectBucket: isSelecting ? { selectedTaskIds.formUnion(ids) } : nil,
                onDeselectBucket: isSelecting ? { selectedTaskIds.subtract(ids) } : nil
            )
            .listRowInsets(taskChildRowInsets)

            if !collapsedPrioritySubkeys.contains(subKey) {
                ForEach(bucket) { task in
                    taskRow(for: task)
                }
            }
        }
    }

    @ViewBuilder
    func taskRow(for task: TaskDetailed) -> some View {
        let snaps = participantsCache.avatarsByTaskId[task.id] ?? []
        if isSelecting {
            TaskSelectionRow(
                isSelected: selectedTaskIds.contains(task.id),
                accentColor: .accentColor,
                onToggle: { toggleSelection(task.id) },
                onLongPress: { performRangeSelect(to: task.id) }
            ) {
                TaskRowView(
                    task: task,
                    user: AuthManager.shared.currentUser!,
                    onTaskTap: {},
                    onTaskUpdate: { Task { await viewModel.load(force: true) } },
                    isTappable: false,
                    isSharedWithMe: isShared(task),
                    allowsSwipeActions: false,
                    participantSnapshots: snaps
                )
                .contentShape(Rectangle())
            }
            .listRowInsets(taskChildRowInsets)
        } else {
            TaskRowView(
                task: task,
                user: AuthManager.shared.currentUser!,
                onTaskTap: { openTaskFromList(task) },
                onTaskUpdate: { Task { await viewModel.load(force: true) } },
                isTappable: true,
                isSharedWithMe: isShared(task),
                allowsSwipeActions: true,
                participantSnapshots: snaps
            )
            .contextMenu {
                Button { taskToEdit = task } label: { Label("Edit", systemImage: "pencil") }
                Button { withAnimation(.snappy) { enterSelectionMode(selecting: task.id) } } label: { Label("Select", systemImage: "checkmark.circle") }
                Divider()
                Button { Task { await setTaskStatus([task], to: .completed) } } label: { Label("Complete", systemImage: "checkmark.circle") }
                Button { Task { await setTaskStatus([task], to: .active) } } label: { Label("Activate", systemImage: "play.circle") }
                Divider()
                Menu {
                    ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                        Button { Task { await setTaskPriority([task], to: p) } } label: { Text(p.displayName) }
                    }
                } label: { Label("Priority", systemImage: "flag") }
                Menu {
                    Button { Task { await moveTask(task, toProject: nil) } } label: {
                        Label("No Project", systemImage: "xmark.circle")
                    }
                    Divider()
                    ForEach(projects.filter(\.isProjectActive)) { project in
                        Button { Task { await moveTask(task, toProject: project) } } label: {
                            if task.projectId == project.id {
                                Label(project.name, systemImage: "checkmark")
                            } else {
                                Text(project.name)
                            }
                        }
                    }
                } label: { Label("Project", systemImage: "folder") }
                Menu {
                    Button { Task { await moveTask(task, toCompany: nil) } } label: {
                        Label("Personal", systemImage: "person")
                    }
                    Divider()
                    ForEach(companies, id: \.id) { company in
                        Button { Task { await moveTask(task, toCompany: company) } } label: {
                            if task.companyId == company.id {
                                Label(company.name, systemImage: "checkmark")
                            } else {
                                Text(company.name)
                            }
                        }
                    }
                } label: { Label("Company", systemImage: "building.2") }
                Divider()
                Button(role: .destructive) { Task { await deleteTasks([task]) } } label: { Label("Delete", systemImage: "trash") }
            }
            .listRowInsets(taskChildRowInsets)
        }
    }

    var emptyStateView: some View {
        let (icon, title, message): (String, String, String) = {
            switch selectedTab {
            case .now:
                return ("checkmark.circle", "Path clear", "No active work right now")
            case .next:
                return ("arrow.right.circle", "Nothing ahead", "Tasks will appear here when scheduled")
            }
        }()
        return VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text(title)
                .font(.system(size: 17, weight: .semibold))
            Text(message)
                .font(.system(size: 14)).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    var activeFiltersChip: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                .foregroundStyle(.blue)
            Text("Filters active")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.blue)
            Spacer()
            Button {
                filterState.clearFilters()
            } label: {
                Text("Clear")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.blue)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.blue.opacity(0.1))
        )
    }
}

// MARK: - Toolbar
private extension TasksView {
    var backButton: some View {
        Button {
            if let onDismiss { onDismiss() } else { dismiss() }
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(width: toolbarControlSize, height: toolbarControlSize)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    var tabSwitcher: some View {
        let trackStroke = colorScheme == .dark ? 0.14 : 0.1
        return ZStack {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.1), radius: 10, x: 0, y: 3)
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(trackStroke), lineWidth: 0.5)

            ZStack {
                Capsule(style: .continuous)
                    .fill(.regularMaterial)
                Capsule(style: .continuous)
                    .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.28 : 0.2))
            }
            .matchedGeometryEffect(id: selectedTab, in: tabNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(TaskNowNextTab.allCases, id: \.self) { tab in
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 14, weight: .medium))
                                .symbolRenderingMode(.hierarchical)
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(selectedTab == tab ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: toolbarControlSize - 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: tab, in: tabNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(width: 220, height: toolbarControlSize)
    }

    var trailingMenu: some View {
        Menu {
            Button { showImport = true } label: {
                Label("Import from Clipboard", systemImage: "doc.on.clipboard")
            }

            Button { showArchive = true } label: {
                Label("History", systemImage: "clock.arrow.circlepath")
            }

            Button { showStats = true } label: {
                Label("Statistics", systemImage: "chart.bar.xaxis")
            }

            Divider()

            Button {
                if let firstId = visibleTasksForSelection.first?.id {
                    enterSelectionMode(selecting: firstId)
                }
            } label: {
                Label("Select", systemImage: "checkmark.circle")
            }

            Button { showingFilter = true } label: {
                Label("Filter & Group", systemImage: "line.3.horizontal.decrease.circle")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
        }
    }
}

// MARK: - Bottom Bar
private extension TasksView {
    @ViewBuilder
    var bottomBarContent: some View {
        if selectedTab == .next {
            EmptyView()
        } else if isSelecting {
            selectionActionBarContent
                .frame(maxWidth: .infinity)
                .padding(.horizontal, tasksListHorizontalContentInset)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
        } else {
            HStack(spacing: 10) {
                floatingSearchPill.frame(maxWidth: 360).layoutPriority(1)
                addFAB
            }
            .padding(.horizontal, tasksListHorizontalContentInset)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
        }
    }

    var floatingSearchPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Search tasks…", text: $filterState.searchText)
                .font(.system(size: 16, weight: .medium))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !filterState.searchText.isEmpty {
                Button { filterState.searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Capsule(style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule(style: .continuous).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    var addFAB: some View {
        let handleTap = {
            if didTriggerBulkAdd { didTriggerBulkAdd = false; return }
            lightImpact()
            Task { await quickCreateTask() }
        }

        return Image(systemName: "plus")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
            .scaleEffect(isPlusPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPlusPressed)
            .contentShape(Circle())
            .onTapGesture(perform: handleTap)
            .onLongPressGesture(
                minimumDuration: 0.35, maximumDistance: 80,
                pressing: { pressing in
                    isPlusPressed = pressing
                    if pressing, !didPressHaptic { didPressHaptic = true; lightImpact() }
                    if !pressing { didPressHaptic = false }
                },
                perform: {
                    didTriggerBulkAdd = true
                    showBulkCreate = true
                    impact()
                }
            )
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Add task")
            .accessibilityHint("Double tap to add one. Press and hold to bulk add.")
            .accessibilityAction { handleTap() }
            .accessibilityAction(named: "Bulk Add") {
                didTriggerBulkAdd = true
                showBulkCreate = true
            }
    }

    var selectionActionBarContent: some View {
        HorizontalOnlyScrollContainer {
            HStack(spacing: 12) {
                selectionAction(icon: "checkmark.circle", label: "Complete") {
                    Task { await setTaskStatusForSelected(to: .completed) }
                }
                selectionBarDivider
                selectionAction(icon: "play.circle", label: "Activate", tint: .blue) {
                    Task { await setTaskStatusForSelected(to: .active) }
                }
                selectionBarDivider
                Menu {
                    ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                        Button { Task { await setTaskPriorityForSelected(to: p) } } label: { Text(p.displayName) }
                    }
                } label: {
                    selectionActionLabel(icon: "flag", label: "Priority", tint: .accentColor)
                }.frame(minWidth: 72)
                selectionBarDivider
                Menu {
                    Button { Task { await moveSelectedTasks(to: nil) } } label: {
                        Label("No Project", systemImage: "xmark.circle")
                    }
                    Divider()
                    ForEach(projects.filter(\.isProjectActive)) { project in
                        Button { Task { await moveSelectedTasks(to: project) } } label: { Text(project.name) }
                    }
                } label: {
                    selectionActionLabel(icon: "folder", label: "Project", tint: .orange)
                }.frame(minWidth: 72)
                selectionBarDivider
                Menu {
                    Button { Task { await moveSelectedTasks(toCompany: nil) } } label: {
                        Label("Personal", systemImage: "person")
                    }
                    Divider()
                    ForEach(companies, id: \.id) { company in
                        Button { Task { await moveSelectedTasks(toCompany: company) } } label: { Text(company.name) }
                    }
                } label: {
                    selectionActionLabel(icon: "building.2", label: "Company", tint: .purple)
                }.frame(minWidth: 72)
                selectionBarDivider
                selectionAction(icon: "person.crop.circle.badge.checkmark", label: "Assign to me", tint: .accentColor) {
                    Task { await assignSelectedTasksToMe() }
                }
                selectionBarDivider
                selectionAction(icon: "trash", label: "Delete", tint: .red) { showDeleteConfirm = true }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 60)
        .frame(maxWidth: .infinity)
        .background(
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color(.separator).opacity(0.6), lineWidth: 1)
                )
        )
        .clipShape(Capsule(style: .continuous))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    var selectionBarDivider: some View {
        RoundedRectangle(cornerRadius: 0.5)
            .fill(Color(.separator).opacity(0.5))
            .frame(width: 1, height: 28)
    }

    func selectionAction(icon: String, label: String, tint: Color = .accentColor, action: @escaping () -> Void) -> some View {
        Button(action: action) { selectionActionLabel(icon: icon, label: label, tint: tint) }
            .buttonStyle(.plain).frame(minWidth: 72)
    }

    func selectionActionLabel(icon: String, label: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(tint)
            Text(label).font(.caption2.weight(.medium)).foregroundStyle(tint.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity, alignment: .center)
        .contentShape(Rectangle())
    }

    func impact() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
    func lightImpact() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}

// MARK: - Helpers
private extension TasksView {
    func isShared(_ task: TaskDetailed) -> Bool {
        guard let me = AuthManager.shared.currentUser else { return false }
        return task.createdBy != me.id
    }
}

// MARK: - Selection
private extension TasksView {
    func enterSelectionMode(selecting id: UUID) {
        selectedTaskIds = [id]
        lastTappedIdForRange = id
    }

    func exitSelectionMode() {
        selectedTaskIds.removeAll()
        lastTappedIdForRange = nil
    }

    func toggleSelection(_ id: UUID) {
        if selectedTaskIds.contains(id) { selectedTaskIds.remove(id) }
        else { selectedTaskIds.insert(id) }
        lastTappedIdForRange = id
    }

    func toggleSelectAll() {
        let all = Set(visibleTasksForSelection.map(\.id))
        if selectedTaskIds.count == all.count { exitSelectionMode() }
        else { selectedTaskIds = all; lastTappedIdForRange = visibleTasksForSelection.first?.id }
    }

    func performRangeSelect(to targetId: UUID) {
        let ordered = visibleTasksForSelection
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetId }) else { return }
        let lastIndex = lastTappedIdForRange.flatMap { lid in ordered.firstIndex(where: { $0.id == lid }) } ?? 0
        let s = min(lastIndex, targetIndex), e = max(lastIndex, targetIndex)
        selectedTaskIds.formUnion(Set(ordered[s...e].map(\.id)))
        lastTappedIdForRange = targetId
    }
}

// MARK: - Create
private extension TasksView {
    func quickCreateTask() async {
        guard let user = AuthManager.shared.currentUser else { return }
        let status: FezerTaskStatus = selectedTab == .now ? .active : .upcoming
        do {
            let store = Store.shared
            let orgId = try await store.ensurePersonalOrgId()
            let v2Status = V2ObjectStatus(rawValue: status.rawValue) ?? .upcoming
            let created = try await store.createTask(
                title: "New Task",
                orgId: orgId,
                description: nil,
                priority: .medium,
                status: v2Status,
                assignedTo: nil,
                projectId: nil,
                categoryId: nil,
                parentTaskId: nil,
                createdBy: user.id
            )
            await viewModel.load(force: true, ensureTaskIds: [created.id])
        } catch { }
    }

    func importParsedTasks(_ group: ParsedTaskGroup) async {
        guard let user = AuthManager.shared.currentUser else { return }
        let status: FezerTaskStatus = selectedTab == .now ? .active : .upcoming
        let headerTitle = group.header ?? "Imported Tasks"

        do {
            let store = Store.shared
            let orgId = try await store.ensurePersonalOrgId()
            let v2Status = V2ObjectStatus(rawValue: status.rawValue) ?? .upcoming
            let priority = FezerTaskPriority.medium
            let createdParent = try await store.createTask(
                title: headerTitle,
                orgId: orgId,
                description: nil,
                priority: priority,
                status: v2Status,
                assignedTo: nil,
                projectId: nil,
                categoryId: nil,
                parentTaskId: nil,
                createdBy: user.id
            )

            for parsed in group.tasks {
                let createdChild = try await store.createTask(
                    title: parsed.title,
                    orgId: orgId,
                    description: nil,
                    priority: priority,
                    status: v2Status,
                    assignedTo: nil,
                    projectId: nil,
                    categoryId: nil,
                    parentTaskId: createdParent.id,
                    createdBy: user.id
                )

                for (idx, item) in parsed.items.enumerated() {
                    let itemObj = try await store.addChecklistItem(
                        taskId: createdChild.id,
                        text: item.text,
                        orgId: orgId,
                        sortOrder: idx,
                        by: user.id
                    )
                    if item.isCompleted {
                        try await store.toggleChecklistItem(itemObj.id, by: user.id)
                    }
                }
            }
            await viewModel.load(force: true)
        } catch { }
    }

    func bulkCreateTasks(_ config: BulkCreateTasksSheet.Config) async {
        guard let user = AuthManager.shared.currentUser else { return }
        let status: FezerTaskStatus = selectedTab == .now ? .active : .upcoming
        let base = config.baseTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeBase = base.isEmpty ? "New Task" : base

        do {
            let store = Store.shared
            let orgId = try await store.ensurePersonalOrgId()
            let v2Status = V2ObjectStatus(rawValue: status.rawValue) ?? .upcoming
            let tp = config.priority
            for idx in 0..<config.quantity {
                let title = config.quantity == 1 ? safeBase : "\(safeBase) \(idx + 1)"
                let initialStatus: V2ObjectStatus = v2Status == .completed ? .active : v2Status
                let created = try await store.createTask(
                    title: title,
                    orgId: orgId,
                    description: nil,
                    priority: tp,
                    status: initialStatus,
                    assignedTo: nil,
                    projectId: nil,
                    categoryId: nil,
                    parentTaskId: nil,
                    dueDate: config.dueDate,
                    createdBy: user.id
                )
                if v2Status == .completed {
                    try await store.completeTask(created.id, by: user.id, hoursLogged: nil)
                }
            }
            await viewModel.load(force: true)
        } catch { }
    }
}

// MARK: - Bulk Actions
private extension TasksView {
    var selectedTasks: [TaskDetailed] {
        let pool = viewModel.tasks
        let lookup = Dictionary(pool.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return selectedTaskIds.compactMap { lookup[$0] }
    }

    func setTaskStatusForSelected(to status: FezerTaskStatus) async {
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        await setTaskStatus(tasks, to: status)
    }

    func setTaskPriorityForSelected(to priority: FezerTaskPriority) async {
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        for var t in tasks { t.priority = priority; _ = await TaskManagerService.shared.updateTask(t) }
        await viewModel.load(force: true)
    }

    func setTaskStatus(_ tasks: [TaskDetailed], to status: FezerTaskStatus) async {
        if status == .completed {
            let ids = Set(tasks.map(\.id))
            viewModel.removeTasks(ids: ids)
            var failed = false
            for t in tasks { if !(await TaskManagerService.shared.completeTask(t)) { failed = true } }
            if failed { await viewModel.load(force: true) }
        } else {
            for t in tasks { _ = await TaskManagerService.shared.activateTask(t) }
            await viewModel.load(force: true)
        }
    }

    func setTaskPriority(_ tasks: [TaskDetailed], to priority: FezerTaskPriority) async {
        for var t in tasks { t.priority = priority; _ = await TaskManagerService.shared.updateTask(t) }
        await viewModel.load(force: true)
    }

    func assignSelectedTasksToMe() async {
        guard let me = AuthManager.shared.currentUser else { return }
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        for t in tasks { _ = await TaskManagerService.shared.assignTask(t, to: me.id) }
        await viewModel.load(force: true)
    }

    func moveSelectedTasks(to project: Obj?) async {
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        for var t in tasks {
            t.projectId = project?.id; t.projectName = project?.name
            _ = await TaskManagerService.shared.updateTask(t)
        }
        await viewModel.load(force: true)
    }

    func moveSelectedTasks(toCompany company: Company?) async {
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        for var t in tasks {
            t.companyId = company?.id; t.companyName = company?.name
            _ = await TaskManagerService.shared.updateTask(t)
        }
        await viewModel.load(force: true)
    }

    func moveTask(_ task: TaskDetailed, toProject project: Obj?) async {
        var t = task
        t.projectId = project?.id; t.projectName = project?.name
        _ = await TaskManagerService.shared.updateTask(t)
        await viewModel.load(force: true)
    }

    func moveTask(_ task: TaskDetailed, toCompany company: Company?) async {
        var t = task
        t.companyId = company?.id; t.companyName = company?.name
        _ = await TaskManagerService.shared.updateTask(t)
        await viewModel.load(force: true)
    }

    func performBulkDelete() async {
        let tasks = selectedTasks; guard !tasks.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) { exitSelectionMode() }
        await deleteTasks(tasks)
    }

    func deleteTasks(_ tasks: [TaskDetailed]) async {
        let ids = Set(tasks.map(\.id))
        viewModel.removeTasks(ids: ids)
        var failed = false
        for t in tasks {
            if !(await TaskManagerService.shared.deleteTask(t)) { failed = true }
        }
        if failed { await viewModel.load(force: true) }
    }
}

// MARK: - Priority subsection (muted, matches inventory category sub-headers)

private struct TaskPriorityCollapsibleSubheader: View {
    let title: String
    let count: Int
    let priority: FezerTaskPriority
    let isCollapsed: Bool
    let onToggle: () -> Void
    var bucketIds: Set<UUID>?
    var onSelectBucket: (() -> Void)?
    var onDeselectBucket: (() -> Void)?

    @State private var extremeHeaderTickStart = Date()

    private let organizer = TaskOrganizer.shared

    private var isExtremeBucket: Bool { priority == .extreme }

    private var subheaderAccent: Color {
        isExtremeBucket ? Color(.systemRed) : Color.secondary
    }

    /// Slower than the former task-row pulse (~1.15s); smooth 0 → 1 opacity via sine.
    private static let extremeSubheaderPulsePeriod: TimeInterval = 2.6

    var body: some View {
        Button(action: onToggle) {
            Group {
                if isExtremeBucket {
                    TimelineView(.periodic(from: extremeHeaderTickStart, by: 1.0 / 12.0)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        let phase = (sin(t * 2 * .pi / Self.extremeSubheaderPulsePeriod) + 1) / 2
                        prioritySubheaderRow.opacity(phase)
                    }
                } else {
                    prioritySubheaderRow
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let onSelectBucket, let onDeselectBucket, bucketIds != nil {
                Button("Select all in group", systemImage: "checkmark.circle") { onSelectBucket() }
                Button("Deselect all in group", systemImage: "circle") { onDeselectBucket() }
            }
        }
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
    }

    private var prioritySubheaderRow: some View {
        HStack(spacing: 8) {
            Image(systemName: organizer.priorityIcon(priority))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(subheaderAccent)
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(isExtremeBucket ? Color(.systemRed) : Color.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(isExtremeBucket ? Color(.systemRed).opacity(0.14) : Color(.tertiarySystemFill))
                )
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(subheaderAccent)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isExtremeBucket ? Color(.systemRed).opacity(0.55) : Color(.tertiaryLabel))
                .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                .animation(.snappy(duration: 0.2), value: isCollapsed)
        }
        .padding(.top, 14)
        .padding(.bottom, 6)
    }
}

// MARK: - Selection Row Wrapper
private struct TaskSelectionRow<Content: View>: View {
    let isSelected: Bool
    let accentColor: Color
    let onToggle: () -> Void
    let onLongPress: () -> Void
    let content: () -> Content

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? accentColor : Color(.tertiaryLabel))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .animation(nil, value: isSelected)
        .gesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in onLongPress() }
                .exclusively(before: TapGesture().onEnded { _ in onToggle() })
        )
    }
}
