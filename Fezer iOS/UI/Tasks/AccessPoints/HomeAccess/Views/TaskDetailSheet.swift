import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Task Detail Sheet
struct TaskDetailSheet: View {
    let task: TaskDetailed
    var onTaskUpdate: (() -> Void)? = nil
    var showsModalDismissButton: Bool = false
    /// From push notification (permission request): open participant permissions sheet immediately.
    var openParticipantPermissionsOnAppear: Bool = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel = TaskDetailViewModel()

    // Inline editing
    @State private var editableTitle: String
    @State private var editableDescription: String
    @FocusState private var titleFocused: Bool
    @FocusState private var descriptionFocused: Bool

    // Live metadata
    @State private var currentStatus: FezerTaskStatus
    @State private var currentPriority: FezerTaskPriority
    @State private var currentStartDate: Date?
    @State private var currentDueDate: Date?
    @State private var currentProjectId: UUID?
    @State private var currentProjectName: String?

    // Date pickers
    @State private var showDatePicker = false
    @State private var showStartDatePicker = false
    @State private var editingDueDate: Date = Date()
    @State private var editingStartDate: Date = Date()

    // Location picker
    @State private var currentLocationId: UUID?
    @State private var showScheduleLocationTreePicker = false
    @State private var locationsForPicker: [LocationWithProgress] = []

    // Navigation & sheets
    @State private var showingCompleteSheet = false
    @State private var showingIssueSheet = false
    @State private var showingEditSheet = false
    @State private var showChatView = false
    @State private var showGallery = false
    @State private var initialGalleryIndex = 0
    @State private var showCompletePrompt = false
    @State private var showAddParticipants = false
    @State private var addParticipantsInAssignMode = false
    @State private var showLeaveConfirmation = false
    /// End timed work first, then offer leave confirmation (`onSuccessfulEnd` → `showLeaveConfirmation`).
    @State private var showEndSessionBeforeLeave = false
    @State private var showPermissionsSheet = false

    // Assignee permissions (live state for toggles)
    @State private var permCanEdit: Bool
    @State private var permCanComplete: Bool
    @State private var permCanLeave: Bool
    @State private var permCanInvite: Bool

    // Attachments
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker = false
    @State private var showCameraPicker = false

    // Share
    @State private var showingShareError = false
    @State private var shareErrorMessage: String?
    @State private var showShareBlockedAlert = false
    @State private var showAddParticipantsBlockedAlert = false
    @State private var showLocationsSheet = false
    /// When server has no start, we default to `Date()` unless the user explicitly removed it in the picker.
    @State private var userRemovedStartDate = false

    // Assignee (live local state so UI updates immediately after assignment)
    @State private var currentAssigneeId: UUID?
    @State private var currentAssigneeName: String?

    // Pending edits (Save batches API calls; baseline used for dirty detection & discard)
    @State private var savedTitle: String
    @State private var savedDescription: String
    @State private var savedStatus: FezerTaskStatus
    @State private var savedPriority: FezerTaskPriority
    @State private var savedStartDate: Date?
    @State private var savedDueDate: Date?
    @State private var savedLocationId: UUID?
    @State private var savedProjectId: UUID?
    @State private var savedProjectName: String?
    @State private var showDiscardEditsConfirmation = false
    @State private var isSavingEdits = false

    // Sub-task navigation
    @State private var navigatingChildTask: TaskDetailed?
    @State private var navigatingParentTask: TaskDetailed?

    // Creator / assignee profile navigation
    @State private var creatorProfileUser: User?
    @State private var assigneeProfileUser: User?
    @State private var participantToShowProfile: TaskParticipant?

    // Save debouncing
    @State private var pendingSave: Task<Void, Never>?
    @State private var pendingPermissionSnapshot: PermissionSnapshot?
    @State private var shouldRefreshParentOnDisappear = false

    private struct PermissionSnapshot: Equatable {
        let canEdit: Bool
        let canComplete: Bool
        let canLeave: Bool
        let canInvite: Bool
    }

    init(
        task: TaskDetailed,
        onTaskUpdate: (() -> Void)? = nil,
        showsModalDismissButton: Bool = false,
        openParticipantPermissionsOnAppear: Bool = false
    ) {
        self.task = task
        self.onTaskUpdate = onTaskUpdate
        self.showsModalDismissButton = showsModalDismissButton
        self.openParticipantPermissionsOnAppear = openParticipantPermissionsOnAppear
        _editableTitle = State(initialValue: task.title)
        _editableDescription = State(initialValue: task.description ?? "")
        _currentStatus = State(initialValue: task.status)
        _currentPriority = State(initialValue: task.priority)
        _currentStartDate = State(initialValue: task.startDate ?? Date())
        _currentDueDate = State(initialValue: task.dueDate)
        _currentLocationId = State(initialValue: task.locationId)
        _currentProjectId = State(initialValue: task.projectId)
        _currentProjectName = State(initialValue: task.projectName)
        _currentAssigneeId = State(initialValue: task.assignedTo)
        _currentAssigneeName = State(initialValue: task.assignedFullName)
        _permCanEdit = State(initialValue: task.assigneeCanEdit)
        _permCanComplete = State(initialValue: task.assigneeCanComplete)
        _permCanLeave = State(initialValue: task.assigneeCanLeave)
        _permCanInvite = State(initialValue: task.assigneeCanInvite)
        _savedTitle = State(initialValue: task.title)
        _savedDescription = State(initialValue: task.description ?? "")
        _savedStatus = State(initialValue: task.status)
        _savedPriority = State(initialValue: task.priority)
        _savedStartDate = State(initialValue: task.startDate)
        _savedDueDate = State(initialValue: task.dueDate)
        _savedLocationId = State(initialValue: task.locationId)
        _savedProjectId = State(initialValue: task.projectId)
        _savedProjectName = State(initialValue: task.projectName)
        TaskDetailContext.currentTask = task
    }

    private var isOverdue: Bool {
        guard let due = currentDueDate else { return false }
        return due < Date() && currentStatus != .completed
    }

    private var hasPendingEdits: Bool {
        guard viewModel.canEditTask(task) else { return false }
        let t = editableTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let d = editableDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let st = savedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let sd = savedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if t != st { return true }
        if d != sd { return true }
        if currentStatus != savedStatus { return true }
        if currentPriority != savedPriority { return true }
        if Self.dueDatesDiffer(currentStartDate, savedStartDate) { return true }
        if Self.dueDatesDiffer(currentDueDate, savedDueDate) { return true }
        if currentLocationId != savedLocationId { return true }
        if currentProjectId != savedProjectId { return true }
        return false
    }

    private var leaveTaskConfirmationDetail: String {
        let uid = AuthManager.shared.currentUser?.id
        let isAssigneeLeaving = uid != nil && task.assignedTo == uid && task.createdBy != uid
        return isAssigneeLeaving
            ? "You will be unassigned from this task. The task creator can reassign it."
            : "You will be removed from this task (collaborator or shared access)."
    }

    private static func dueDatesDiffer(_ a: Date?, _ b: Date?) -> Bool {
        switch (a, b) {
        case (nil, nil): return false
        case (nil, _), (_, nil): return true
        case let (x?, y?): return abs(x.timeIntervalSince(y)) > 0.5
        }
    }

    /// Draft + saved + server — matches what the schedule/location chips show so gating isn’t stricter than the UI.
    private var effectiveStartDate: Date? { currentStartDate ?? savedStartDate ?? task.startDate }
    private var effectiveDueDate: Date? { currentDueDate ?? savedDueDate ?? task.dueDate }
    private var effectiveLocationId: UUID? { currentLocationId ?? savedLocationId ?? task.locationId }

    /// Project location or task location satisfies the requirement.
    private var hasValidLocation: Bool {
        if effectiveLocationId != nil { return true }
        if let proj = task.projectLocation, !proj.isEmpty { return true }
        return false
    }

    /// Task can be shared only when due date and location are set (including unsaved edits).
    private var canShare: Bool {
        effectiveDueDate != nil && hasValidLocation
    }

    /// Task can add participants when start, due, and location are set (including unsaved edits in this sheet).
    private var canAddParticipants: Bool {
        effectiveStartDate != nil && effectiveDueDate != nil && hasValidLocation
    }

    private var canCreateLocation: Bool {
        task.projectId != nil && task.companyId != nil
    }

    var body: some View {
        taskDetailAlertsLayer
    }

    /// Split from `body` so the Swift type checker can finish in reasonable time.
    private var taskDetailScrollAndChrome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if task.parentTaskId != nil {
                    parentBreadcrumb.padding(.bottom, 8)
                }
                detailsContainer.padding(.bottom, 20)
                participationRequestsAndJoinSection.padding(.bottom, 20)
                if currentStatus == .pendingCompletionReview {
                    completionReviewBanner
                        .padding(.bottom, 20)
                }
                participantsContainer.padding(.bottom, 20)
                activityContainer.padding(.bottom, 100)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissKeyboardOnTap()
        .background(Color(.systemGroupedBackground))
        .navigationDestination(item: $creatorProfileUser) { user in
            ProfileView(user: user)
                .onDisappear { creatorProfileUser = nil }
        }
        .navigationDestination(item: $assigneeProfileUser) { user in
            ProfileView(user: user)
                .onDisappear { assigneeProfileUser = nil }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(hasPendingEdits)
        .interactiveDismissDisabled(hasPendingEdits)
        .toolbar { toolbarContent }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(
            colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground),
            for: .navigationBar
        )
        .toolbar(.hidden, for: .tabBar)
    }

    private var taskDetailWithLifecycle: some View {
        taskDetailScrollAndChrome
            .task(id: task.id) {
                await viewModel.loadTaskData(for: task)
            }
            .onAppear {
                Task { await promoteUpcomingIfStartPassed() }
                if openParticipantPermissionsOnAppear, viewModel.canManageParticipantPermissions(task) {
                    showPermissionsSheet = true
                }
            }
            .onChange(of: task.id) { _, _ in
                userRemovedStartDate = false
                applyTaskSnapshotToLocalState()
            }
            .onChange(of: viewModel.progressPercent) { _, newVal in
                handleProgressPercentChange(newVal)
            }
            .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
                Task { await syncTaskStatusFromStore() }
            }
            .onChange(of: viewModel.delegateSuccessMessage) { _, msg in
                if msg != nil { onTaskUpdate?() }
            }
            .onDisappear {
                if shouldRefreshParentOnDisappear {
                    onTaskUpdate?()
                    shouldRefreshParentOnDisappear = false
                }
            }
            .refreshable { await viewModel.loadTaskData(for: task) }
    }

    private var taskDetailSheetsLayer: some View {
        taskDetailWithLifecycle
        .sheet(isPresented: $showingCompleteSheet) {
            CompleteTaskSheet(task: task, onTaskUpdate: onTaskUpdate)
        }
        .sheet(isPresented: $showingIssueSheet) {
            FlagIssueSheet(task: task)
        }
        .sheet(isPresented: $showingEditSheet) {
            EditTaskSheet(task: task)
        }
        .sheet(isPresented: $showDatePicker) { dueDateSheet }
        .sheet(isPresented: $showStartDatePicker) { startDateSheet }
        .sheet(isPresented: $showScheduleLocationTreePicker) {
            LocationChecklistPickerView(
                viewModel: LocationChecklistPickerViewModel(
                    taskId: task.id,
                    projectId: currentProjectId ?? task.projectId,
                    companyId: task.companyId,
                    showsProjectRoots: true
                ),
                onAssignTaskLocation: { projectId, locationId in
                    currentProjectId = projectId
                    currentLocationId = locationId
                    showScheduleLocationTreePicker = false
                    Task { @MainActor in
                        if let p = try? await Store.shared.object(id: projectId) {
                            currentProjectName = p.name
                        }
                        await refreshLocationsForPicker(projectId: projectId)
                    }
                },
                onClearLocation: {
                    currentLocationId = nil
                    showScheduleLocationTreePicker = false
                }
            )
        }
        .sheet(isPresented: $showLocationsSheet) {
            if let projectId = currentProjectId ?? task.projectId,
               let companyId = task.companyId {
                LocationsView(
                    projectId: projectId,
                    companyId: companyId,
                    projectName: currentProjectName ?? task.projectName ?? "Project"
                ) {
                    showLocationsSheet = false
                    onTaskUpdate?()
                }
            }
        }
        .sheet(item: $participantToShowProfile) { participant in
            if let uid = participant.userId {
                NavigationStack {
                    ProfileView(user: User(id: uid, email: participant.email ?? "", role: .user))
                }
            }
        }
        .sheet(isPresented: $showAddParticipants, onDismiss: {
            addParticipantsInAssignMode = false
        }) {
            NavigationStack {
                AddParticipantsSheet(
                    task: task,
                    assignMode: addParticipantsInAssignMode,
                    onAdded: {
                        Task { await viewModel.loadCollaborators(for: task) }
                        onTaskUpdate?()
                    },
                    onAssigned: { userId, displayName in
                        currentAssigneeId = userId
                        currentAssigneeName = displayName
                        shouldRefreshParentOnDisappear = true
                    }
                )
            }
        }
    }

    private var taskDetailCoversLayer: some View {
        taskDetailSheetsLayer
        .fullScreenCover(isPresented: $showGallery) {
            NavigationStack {
                AttachmentsGalleryView(
                    viewModel: viewModel,
                    attachments: viewModel.taskAttachments,
                    initialIndex: initialGalleryIndex
                )
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Done") { showGallery = false }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showChatView) {
            NavigationStack {
                TaskChatFullScreenView(task: task, viewModel: viewModel)
                    .environmentObject(ProfileContextStore.shared)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Done") { showChatView = false }
                        }
                    }
            }
        }
        .fullScreenCover(isPresented: $showEndSessionBeforeLeave) {
            EndSessionSheet(
                task: task,
                viewModel: viewModel,
                isPresented: $showEndSessionBeforeLeave,
                onSuccessfulEnd: {
                    showLeaveConfirmation = true
                }
            )
        }
        .fullScreenCover(item: $navigatingChildTask) { child in
            NavigationStack {
                TaskDetailSheet(
                    task: child,
                    onTaskUpdate: {
                        Task { await viewModel.reloadChildTasks(for: task) }
                        onTaskUpdate?()
                    },
                    showsModalDismissButton: true
                )
            }
        }
        .fullScreenCover(item: $navigatingParentTask) { parent in
            NavigationStack {
                TaskDetailSheet(
                    task: parent,
                    onTaskUpdate: onTaskUpdate,
                    showsModalDismissButton: true
                )
            }
        }
    }

    private var taskDetailAlertsLayer: some View {
        taskDetailCoversLayer
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.clearError() }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .alert("Couldn't create invite", isPresented: $showingShareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage ?? "Please try again.")
        }
        .confirmationDialog("Add schedule and location first", isPresented: $showShareBlockedAlert, titleVisibility: .visible) {
            Button("Choose Location") {
                showShareBlockedAlert = false
                loadLocationsAndShowPicker()
            }
            if canCreateLocation {
                Button("Create Location") {
                    showShareBlockedAlert = false
                    showLocationsSheet = true
                }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Set a due date and location for this task before sharing. Project location is valid, or choose or create a specific location.")
        }
        .alert("Add participants", isPresented: $showAddParticipantsBlockedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please set time and location before adding participants.")
        }
        .alert("Mark as complete?", isPresented: $showCompletePrompt) {
            Button("No", role: .cancel) {}
            Button("Yes") {
                Task {
                    do {
                        guard let actorId = AuthManager.shared.currentUser?.id else { return }
                        try await Store.shared.completeTask(task.id, by: actorId, hoursLogged: nil)
                        onTaskUpdate?()
                    } catch {
                        await MainActor.run { viewModel.errorMessage = error.localizedDescription }
                    }
                }
            }
        } message: {
            Text("Progress is at 100%. Move to completed?")
        }
        .confirmationDialog("Leave this task?", isPresented: $showLeaveConfirmation, titleVisibility: .visible) {
            Button("Leave Task", role: .destructive) {
                Task {
                    await viewModel.leaveTask(task)
                    onTaskUpdate?()
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(leaveTaskConfirmationDetail)
        }
        .confirmationDialog("Discard changes?", isPresented: $showDiscardEditsConfirmation, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                revertEditsToSavedBaseline()
                dismiss()
            }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("Your edits won’t be saved.")
        }
    }
}

// MARK: - Progress → complete prompt
private extension TaskDetailSheet {
    func handleProgressPercentChange(_ newPercent: Int) {
        guard newPercent == 100 else { return }
        guard currentStatus != .completed else { return }
        guard currentStatus != .pendingCompletionReview else { return }
        showCompletePrompt = true
    }
}

// MARK: - Content Sections
private extension TaskDetailSheet {

    var parentBreadcrumb: some View {
        Button {
            if let parent = viewModel.parentTask {
                navigatingParentTask = parent.asTaskDetailed()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                Image(systemName: "list.bullet.indent")
                    .font(.system(size: 11, weight: .semibold))
                Text(viewModel.parentTask?.name ?? "Parent Task")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundColor(.blue)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule(style: .continuous).fill(Color.blue.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.parentTask == nil)
    }

    @ViewBuilder
    var titleSection: some View {
        if viewModel.canEditTask(task) && !isSavingEdits {
            TextField("Task title", text: $editableTitle, axis: .vertical)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.primary)
                .focused($titleFocused)
                .submitLabel(.done)
                .onSubmit { titleFocused = false }
        } else {
            Text(editableTitle)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.primary)
                .textSelection(.enabled)
        }
    }

    var createdBySection: some View {
        HStack(spacing: 8) {
            if let creator = task.creatorFullName {
                Text("Created by: ")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Button {
                    Task { await loadCreatorAndNavigate() }
                } label: {
                    Text(creator)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }
            if let me = AuthManager.shared.currentUser, task.createdBy != me.id {
                Text("Shared")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.blue)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.blue.opacity(0.1)))
            }
        }
    }

    var assignedToSection: some View {
        HStack(spacing: 8) {
            Text("Assigned to: ")
                .font(.subheadline)
                .foregroundColor(.secondary)

            if let assigneeId = currentAssigneeId {
                let name = currentAssigneeName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let label = (name?.isEmpty == false) ? name! : "Assigned"

                HStack(spacing: 6) {
                    Button {
                        Task { await loadAssigneeAndNavigate(assigneeId) }
                    } label: {
                        Text(label)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.blue)
                    }
                    .buttonStyle(.plain)

                    Text(TaskParticipant.Role.assignee.displayName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.orange.opacity(0.12)))

                    if viewModel.canEditTask(task) {
                        Button {
                            addParticipantsInAssignMode = true
                            showAddParticipants = true
                        } label: {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .task(id: assigneeId) {
                    let needsFetch = await MainActor.run {
                        (currentAssigneeName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty
                    }
                    guard needsFetch else { return }
                    if let u = try? await Store.shared.lookupUser(assigneeId) {
                        let dn = u.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !dn.isEmpty else { return }
                        await MainActor.run {
                            let existing = currentAssigneeName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            if existing.isEmpty { currentAssigneeName = dn }
                        }
                    }
                }
            } else if viewModel.canEditTask(task) {
                Button {
                    addParticipantsInAssignMode = true
                    showAddParticipants = true
                } label: {
                    Text("Add people")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            } else {
                Text("None")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.secondary)
            }
        }
    }

    var detailsContainer: some View {
        VStack(alignment: .leading, spacing: 12) {
            titleSection
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            directionsSection
            TaskAttachmentsSection(
                viewModel: viewModel,
                selectedPhotoItems: $selectedPhotoItems,
                showDocumentPicker: $showDocumentPicker,
                showCameraPicker: $showCameraPicker,
                showGallery: $showGallery,
                initialGalleryIndex: $initialGalleryIndex,
                task: task,
                embeddedInCard: true
            )
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            scheduleLocationMetadataStrip
            metadataStrip
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            TaskInventoryAllocationSection(task: task, viewModel: viewModel)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    var metadataStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if viewModel.canEditTask(task) {
                    Menu {
                        ForEach(FezerTaskStatus.userSelectableStatuses, id: \.self) { s in
                            Button(s.displayName) { currentStatus = s }
                        }
                    } label: {
                        chip(icon: statusIcon, text: currentStatus.displayName, color: statusColor)
                    }
                } else {
                    chip(icon: statusIcon, text: currentStatus.displayName, color: statusColor)
                }

                if viewModel.canEditTask(task) {
                    Menu {
                        ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                            Button(p.displayName) { currentPriority = p }
                        }
                    } label: {
                        chip(icon: "flag.fill", text: currentPriority.displayName, color: priorityColor)
                    }
                } else {
                    chip(icon: "flag.fill", text: currentPriority.displayName, color: priorityColor)
                }
            }
        }
    }

    var activityContainer: some View {
        VStack(alignment: .leading, spacing: 12) {
            TaskStepsSection(task: task, viewModel: viewModel) { child in
                navigatingChildTask = child.asTaskDetailed()
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func savePermissions() {
        pendingSave?.cancel()
        let snapshot = PermissionSnapshot(
            canEdit: permCanEdit,
            canComplete: permCanComplete,
            canLeave: permCanLeave,
            canInvite: permCanInvite
        )
        pendingPermissionSnapshot = snapshot
        pendingSave = Task {
            do {
                try await Task.sleep(nanoseconds: 400_000_000)
            } catch {
                return
            }
            await persistPermissions(snapshot)
        }
    }

    private func persistPermissions(_ snapshot: PermissionSnapshot) async {
        await viewModel.updatePermissions(
            for: task,
            canEdit: snapshot.canEdit,
            canComplete: snapshot.canComplete,
            canLeave: snapshot.canLeave,
            canInvite: snapshot.canInvite
        )
        await MainActor.run {
            pendingPermissionSnapshot = nil
            shouldRefreshParentOnDisappear = true
        }
    }

    private func flushPendingPermissionSaves() async {
        pendingSave?.cancel()
        pendingSave = nil
        if let snapshot = pendingPermissionSnapshot {
            await persistPermissions(snapshot)
        }
        await viewModel.flushPendingCollaboratorPermissionSaves(for: task)
    }

    private var taskScheduleLocationDisplayText: String? {
        if let id = currentLocationId,
           let loc = locationsForPicker.first(where: { $0.id == id }) {
            return loc.fullLabel
        }
        return task.locationPath ?? task.locationName ?? task.spatialLabel
    }

    /// Start, due, location — capsule `chip` row (status / priority sit on the next row, below the divider).
    private var scheduleLocationMetadataStrip: some View {
        let canEditSchedule = viewModel.canEditTask(task)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if canEditSchedule {
                    Button {
                        editingStartDate = currentStartDate ?? Date()
                        showStartDatePicker = true
                    } label: {
                        chip(
                            icon: "play.circle.fill",
                            text: currentStartDate.map { scheduleRowDateTime($0) } ?? "Start",
                            color: .blue
                        )
                    }
                    .buttonStyle(.plain)
                    Button {
                        editingDueDate = currentDueDate ?? Date().addingTimeInterval(86400)
                        showDatePicker = true
                    } label: {
                        chip(
                            icon: task.isOverdue ? "exclamationmark.circle.fill" : "flag.fill",
                            text: currentDueDate.map { scheduleRowDateTime($0) } ?? "Due",
                            color: task.isOverdue ? .red : .orange
                        )
                    }
                    .buttonStyle(.plain)
                    Button { loadLocationsAndShowPicker() } label: {
                        chip(
                            icon: "mappin.circle.fill",
                            text: taskScheduleLocationDisplayText ?? "Choose…",
                            color: taskScheduleLocationDisplayText == nil ? Color.secondary : .green
                        )
                    }
                    .buttonStyle(.plain)
                } else {
                    if let start = currentStartDate {
                        chip(icon: "play.circle.fill", text: scheduleRowDateTime(start), color: .blue)
                    }
                    if let due = currentDueDate {
                        chip(
                            icon: task.isOverdue ? "exclamationmark.circle.fill" : "flag.fill",
                            text: scheduleRowDateTime(due),
                            color: task.isOverdue ? .red : .orange
                        )
                    }
                    if let loc = taskScheduleLocationDisplayText, !loc.isEmpty {
                        chip(icon: "mappin.circle.fill", text: loc, color: .green)
                    }
                    if currentStartDate == nil && currentDueDate == nil && (taskScheduleLocationDisplayText == nil || taskScheduleLocationDisplayText?.isEmpty == true) {
                        Text("No schedule or location")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    var directionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Directions")
            if viewModel.canEditTask(task) && !isSavingEdits {
                TextField("Add directions", text: $editableDescription, axis: .vertical)
                    .font(.body)
                    .foregroundColor(.primary)
                    .focused($descriptionFocused)
                    .lineLimit(1...30)
                    .onChange(of: descriptionFocused) { _, focused in
                        if !focused { saveDescriptionIfChanged() }
                    }
            } else {
                Text(editableDescription.isEmpty ? "No directions provided" : editableDescription)
                    .font(.body)
                    .foregroundColor(editableDescription.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
            }
        }
    }

    /// Non-participants can request access; creator sees pending requests and can approve or decline.
    private var participationRequestsAndJoinSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.canManageTask(task), !viewModel.pendingParticipationRequests.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("Join requests")
                    ForEach(viewModel.pendingParticipationRequests) { row in
                        HStack(alignment: .center, spacing: 10) {
                            Text(row.requesterDisplayName)
                                .font(.subheadline.weight(.semibold))
                            Spacer(minLength: 0)
                            Button("Decline") {
                                Task { await viewModel.declineParticipationRequest(row, task: task) }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isResolvingParticipationRequest)
                            Button("Approve") {
                                Task { await viewModel.approveParticipationRequest(row, task: task) }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.isResolvingParticipationRequest)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }

            if viewModel.canRequestToJoinTask(task) {
                VStack(alignment: .leading, spacing: 12) {
                    sectionLabel("Participation")
                    if viewModel.didSendParticipationRequest {
                        Label("Request sent. The task creator will be notified.", systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("You’re not on this task yet. Ask the creator to add you as a collaborator.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button {
                            Task { await viewModel.requestToJoinTask(task) }
                        } label: {
                            Label("Request to join", systemImage: "person.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isSendingParticipationRequest)
                        if let msg = viewModel.participationRequestSubmitFailedMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
        }
    }

    var participantsContainer: some View {
        VStack(alignment: .leading, spacing: 10) {
            createdBySection
            assignedToSection
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            TaskDetailParticipantsSection(
                task: task,
                viewModel: viewModel,
                onAddParticipants: {
                    if canAddParticipants { showAddParticipants = true } else { showAddParticipantsBlockedAlert = true }
                },
                selectedParticipantForProfile: $participantToShowProfile,
                onManagePermissions: { showPermissionsSheet = true },
                onLeaveTask: { presentLeaveTaskFlow() }
            )
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .sheet(isPresented: $showPermissionsSheet) {
            ParticipantPermissionsSheet(
                task: task,
                canManage: viewModel.canManageParticipantPermissions(task),
                canEdit: $permCanEdit,
                canComplete: $permCanComplete,
                canLeave: $permCanLeave,
                canInvite: $permCanInvite,
                onSave: { savePermissions() },
                onDone: { await flushPendingPermissionSaves() },
                onCollaboratorPermissionsSave: { collaboratorId, e, c, l, i in
                    viewModel.scheduleCollaboratorPermissionsSave(
                        for: task,
                        collaboratorId: collaboratorId,
                        canEdit: e,
                        canComplete: c,
                        canLeave: l,
                        canInvite: i
                    )
                }
            )
            .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - UI Components
private extension TaskDetailSheet {

    func chip(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(text)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundColor(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(color.opacity(0.12)))
    }

    func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
            .kerning(0.5)
    }

    var statusIcon: String {
        switch currentStatus {
        case .upcoming: return "clock"
        case .active: return "bolt.fill"
        case .completed: return "checkmark.circle.fill"
        case .onHold: return "pause.circle.fill"
        case .cancelled: return "xmark.circle.fill"
        case .pendingCompletionReview: return "person.crop.circle.badge.questionmark"
        }
    }

    var statusColor: Color {
        switch currentStatus {
        case .upcoming: return .blue
        case .active: return .green
        case .completed: return .green
        case .onHold: return .orange
        case .cancelled: return .red
        case .pendingCompletionReview: return .teal
        }
    }

    private var completionReviewBanner: some View {
        let isCreator = AuthManager.shared.currentUser?.id == task.createdBy
        return VStack(alignment: .leading, spacing: 12) {
            Label("Completion submitted for your review", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
            Text(isCreator
                 ? "Someone marked this task complete. Confirm if the work meets your standard, or send it back to active."
                 : "The task creator needs to confirm before this is fully complete.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if isCreator {
                HStack(spacing: 12) {
                    Button {
                        Task { await rejectCompletionReviewFromBanner() }
                    } label: {
                        Text("Not done yet")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button {
                        Task { await confirmCompletionReviewFromBanner() }
                    } label: {
                        Text("Confirm complete")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.teal.opacity(colorScheme == .dark ? 0.18 : 0.12))
        )
    }

    private func syncTaskStatusFromStore() async {
        guard let obj = try? await Store.shared.object(id: task.id), obj.isTask else { return }
        let st = obj.taskStatus
        await MainActor.run {
            currentStatus = st
            savedStatus = st
        }
    }

    private func confirmCompletionReviewFromBanner() async {
        guard let uid = AuthManager.shared.currentUser?.id else { return }
        do {
            try await Store.shared.confirmTaskCompletionByCreator(task.id, by: uid, hoursLogged: nil)
            await MainActor.run {
                currentStatus = .completed
                savedStatus = .completed
                onTaskUpdate?()
            }
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }

    private func rejectCompletionReviewFromBanner() async {
        guard let uid = AuthManager.shared.currentUser?.id else { return }
        do {
            try await Store.shared.rejectTaskCompletionReview(task.id, by: uid)
            await MainActor.run {
                currentStatus = .active
                savedStatus = .active
                onTaskUpdate?()
            }
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }

    var priorityColor: Color {
        switch currentPriority {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }

    func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }

    func scheduleRowDateTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d, h:mm a"
        return f.string(from: date)
    }
}

// MARK: - Toolbar
private extension TaskDetailSheet {

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            HStack(spacing: 6) {
                Circle()
                    .fill(task.priorityDotColor)
                    .frame(width: 8, height: 8)
                Text(task.parentTaskId != nil ? "Step" : "Task")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
        }
        if hasPendingEdits {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    showDiscardEditsConfirmation = true
                }
                .disabled(isSavingEdits)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 16) {
                    Button {
                        showChatView = true
                    } label: {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 18))
                    }
                    .accessibilityLabel("Chat")
                    Button(action: { saveAllPendingEdits() }) {
                        if isSavingEdits {
                            ProgressView()
                        } else {
                            Text("Save").fontWeight(.semibold)
                        }
                    }
                    .disabled(isSavingEdits)
                }
            }
        } else {
            if showsModalDismissButton {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 16) {
                    Button {
                        showChatView = true
                    } label: {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 18))
                    }
                    .accessibilityLabel("Chat")
                    moreMenu
                }
            }
        }
    }

    func performShare() {
        guard canShare else {
            showShareBlockedAlert = true
            return
        }
        Task {
            let message = "Hi, I would like to invite you to work with me on \(task.title). Please click the link below and accept the invite."
            do {
                guard (try await Store.shared.object(id: task.id)) != nil else { throw TaskError.invalidData }
                let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
                if let url = URL(string: base)?.appendingPathComponent("tasks").appendingPathComponent(task.id.uuidString) {
                    let items: [Any] = [message, url]
                    let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.keyWindow?.rootViewController {
                        root.present(av, animated: true)
                    }
                }
            } catch {
                let items: [Any] = [message]
                let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let root = scene.keyWindow?.rootViewController {
                    root.present(av, animated: true)
                }
                shareErrorMessage = error.localizedDescription
                showingShareError = true
            }
        }
    }

    func presentLeaveTaskFlow() {
        viewModel.loadSessionState(for: task.id)
        if viewModel.isTaskSessionActive(for: task.id) {
            viewModel.loadEndRequirements(for: task.id)
            showEndSessionBeforeLeave = true
        } else {
            showLeaveConfirmation = true
        }
    }

    var moreMenu: some View {
        Menu {
            Button { performShare() } label: {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .disabled(!canShare)
            if viewModel.canCompleteTask(task) {
                Button { showingCompleteSheet = true } label: {
                    Label("Complete Task", systemImage: "checkmark.circle")
                }
            }
            Button { showingIssueSheet = true } label: {
                Label("Flag Issue", systemImage: "exclamationmark.triangle")
            }
            if viewModel.canEditTask(task) {
                Button { showingEditSheet = true } label: {
                    Label("All Fields", systemImage: "slider.horizontal.3")
                }
            }
            if viewModel.canLeaveTask(task) {
                Divider()
                Button(role: .destructive) {
                    presentLeaveTaskFlow()
                } label: {
                    Label("Leave Task", systemImage: "arrow.right.circle")
                }
            }
            if viewModel.canManageTask(task) {
                Divider()
                Button(role: .destructive) {
                    Task {
                        await viewModel.deleteTask(task)
                        onTaskUpdate?()
                        dismiss()
                    }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 16))
        }
    }
}

// MARK: - Date & Location Sheets
private extension TaskDetailSheet {

    var dueDateSheet: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Due Date",
                    selection: $editingDueDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .padding()
                Spacer()
            }
            .navigationTitle("Due Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Remove") {
                        showDatePicker = false
                        currentDueDate = nil
                    }
                    .foregroundColor(.red)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        showDatePicker = false
                        currentDueDate = editingDueDate
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { editingDueDate = currentDueDate ?? Date().addingTimeInterval(86400) }
    }

    var startDateSheet: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Start Date",
                    selection: $editingStartDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .padding()
                Spacer()
            }
            .navigationTitle("Start Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Remove") {
                        showStartDatePicker = false
                        userRemovedStartDate = true
                        currentStartDate = nil
                    }
                    .foregroundColor(.red)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        showStartDatePicker = false
                        userRemovedStartDate = false
                        currentStartDate = editingStartDate
                        applyStatusDerivedFromStartDate()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { editingStartDate = currentStartDate ?? Date() }
    }

    func loadLocationsAndShowPicker() {
        showScheduleLocationTreePicker = true
    }

    @MainActor
    func refreshLocationsForPicker(projectId: UUID) async {
        do {
            let locs = try await LocationService.shared.fetchLocationsWithProgress(projectId: projectId)
            locationsForPicker = locs
        } catch {
            viewModel.errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Profile Navigation
private extension TaskDetailSheet {

    func loadCreatorAndNavigate() async {
        let creatorId = task.createdBy
        do {
            let user = try await ProfileService.shared.fetchUserProfile(userId: creatorId)
            await MainActor.run { creatorProfileUser = user }
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }

    func loadAssigneeAndNavigate(_ assigneeId: UUID) async {
        do {
            let user = try await ProfileService.shared.fetchUserProfile(userId: assigneeId)
            await MainActor.run { assigneeProfileUser = user }
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }
}

// MARK: - Task snapshot → local editor state
private extension TaskDetailSheet {

    func applyTaskSnapshotToLocalState() {
        currentAssigneeId = task.assignedTo
        currentAssigneeName = task.assignedFullName
        currentStatus = task.status
        currentPriority = task.priority
        if let s = task.startDate {
            currentStartDate = s
            userRemovedStartDate = false
        } else if !userRemovedStartDate {
            currentStartDate = Date()
        }
        currentDueDate = task.dueDate
        currentLocationId = task.locationId
        currentProjectId = task.projectId
        currentProjectName = task.projectName
        savedStatus = task.status
        savedPriority = task.priority
        savedStartDate = task.startDate
        savedDueDate = task.dueDate
        savedLocationId = task.locationId
        savedProjectId = task.projectId
        savedProjectName = task.projectName
        permCanEdit = task.assigneeCanEdit
        permCanComplete = task.assigneeCanComplete
        permCanLeave = task.assigneeCanLeave
        permCanInvite = task.assigneeCanInvite
        applyStatusDerivedFromStartDate()
    }
}

// MARK: - Promote Upcoming → Active
private extension TaskDetailSheet {

    /// When an upcoming task's start date/time has arrived, promote to active.
    func promoteUpcomingIfStartPassed() async {
        guard task.status == .upcoming, let start = task.startDate, start <= Date() else { return }
        guard let actorId = AuthManager.shared.currentUser?.id else { return }
        do {
            try await Store.shared.setTaskStatus(task.id, status: .active, by: actorId)
            await MainActor.run {
                currentStatus = .active
                savedStatus = .active
            }
            onTaskUpdate?()
        } catch { }
    }
}

// MARK: - Save Helpers
private extension TaskDetailSheet {

    /// Keeps status in sync with start: future start → upcoming; now or past → active (unless completed/cancelled).
    func applyStatusDerivedFromStartDate() {
        guard currentStatus != .completed, currentStatus != .cancelled else { return }
        guard let start = currentStartDate else { return }
        currentStatus = start > Date() ? .upcoming : .active
    }

    func commitSavedBaselineFromCurrentState() {
        savedTitle = editableTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        savedDescription = editableDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        savedStatus = currentStatus
        savedPriority = currentPriority
        savedStartDate = currentStartDate
        savedDueDate = currentDueDate
        savedLocationId = currentLocationId
        savedProjectId = currentProjectId
        savedProjectName = currentProjectName
    }

    func revertEditsToSavedBaseline() {
        editableTitle = savedTitle
        editableDescription = savedDescription
        currentStatus = savedStatus
        currentPriority = savedPriority
        if savedStartDate != nil {
            currentStartDate = savedStartDate
        } else if !userRemovedStartDate {
            currentStartDate = Date()
        } else {
            currentStartDate = savedStartDate
        }
        currentDueDate = savedDueDate
        currentLocationId = savedLocationId
        currentProjectId = savedProjectId
        currentProjectName = savedProjectName
    }

    /// Persists directions when the field loses focus and text changed (avoids waiting for toolbar Save).
    func saveDescriptionIfChanged() {
        guard viewModel.canEditTask(task) else { return }
        let trimmed = editableDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseline = savedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != baseline else { return }
        Task { @MainActor in
            var updated = task
            updated.description = trimmed.isEmpty ? nil : trimmed
            let ok = await TaskManagerService.shared.updateTask(updated)
            if ok {
                savedDescription = trimmed
                onTaskUpdate?()
            } else {
                viewModel.errorMessage = TaskManagerService.shared.errorMessage ?? "Couldn’t save directions."
            }
        }
    }

    func saveAllPendingEdits() {
        guard !isSavingEdits else { return }
        let trimmedTitle = editableTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            viewModel.errorMessage = "Title cannot be empty."
            return
        }
        isSavingEdits = true
        Task { @MainActor in
            var updated = task
            updated.title = trimmedTitle
            let d = editableDescription.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.description = d.isEmpty ? nil : d
            // Derive status from start date when set: future → upcoming, now or past → active
            if let start = currentStartDate, currentStatus != .completed, currentStatus != .cancelled {
                updated.status = start > Date() ? .upcoming : .active
                currentStatus = updated.status
            } else {
                updated.status = currentStatus
            }
            updated.priority = currentPriority
            updated.assignedTo = currentAssigneeId
            updated.assignedFullName = currentAssigneeName
            updated.startDate = currentStartDate
            updated.dueDate = currentDueDate
            updated.locationId = currentLocationId
            if let lid = currentLocationId,
               let loc = locationsForPicker.first(where: { $0.id == lid }) {
                updated.locationName = loc.name
                updated.locationPath = loc.fullLabel
                updated.locationCode = loc.code
                updated.locationTypeName = loc.locationType
            } else if currentLocationId == nil {
                updated.locationName = nil
                updated.locationPath = nil
                updated.locationCode = nil
                updated.locationTypeName = nil
            }
            updated.projectId = currentProjectId
            updated.projectName = currentProjectName
            let ok = await TaskManagerService.shared.updateTask(updated)
            isSavingEdits = false
            if ok {
                commitSavedBaselineFromCurrentState()
                onTaskUpdate?()
            } else {
                viewModel.errorMessage = TaskManagerService.shared.errorMessage ?? "Couldn’t save changes."
            }
        }
    }

    func updateProject(_ projectId: UUID?) async {
        do {
            guard var obj = try await Store.shared.object(id: task.id) else { return }
            obj.projectId = projectId
            var projName: String?
            if let pid = projectId, let proj = try? await Store.shared.object(id: pid) {
                projName = proj.name
            }
            obj.projectName = projName
            try await Store.shared.update(obj)
            await MainActor.run {
                currentProjectId = projectId
                currentProjectName = projName
            }
            onTaskUpdate?()
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }
}
