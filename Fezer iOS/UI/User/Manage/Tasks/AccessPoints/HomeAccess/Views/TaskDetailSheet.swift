import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Task Detail Sheet
struct TaskDetailSheet: View {
    let task: TaskDetailed
    var onTaskUpdate: (() -> Void)? = nil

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
    @State private var showLeaveConfirmation = false
    @State private var showPermissionsSheet = false

    // Assignee permissions (live state for toggles)
    @State private var permCanEdit: Bool
    @State private var permCanComplete: Bool
    @State private var permCanLeave: Bool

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

    // Creator profile navigation
    @State private var creatorProfileUser: User?
    @State private var participantToShowProfile: TaskParticipant?

    // Save debouncing
    @State private var pendingSave: Task<Void, Never>?
    @State private var pendingPermissionSnapshot: PermissionSnapshot?
    @State private var shouldRefreshParentOnDisappear = false

    private struct PermissionSnapshot: Equatable {
        let canEdit: Bool
        let canComplete: Bool
        let canLeave: Bool
    }

    init(task: TaskDetailed, onTaskUpdate: (() -> Void)? = nil) {
        self.task = task
        self.onTaskUpdate = onTaskUpdate
        _editableTitle = State(initialValue: task.title)
        _editableDescription = State(initialValue: task.description ?? "")
        _currentStatus = State(initialValue: task.status)
        _currentPriority = State(initialValue: task.priority)
        _currentStartDate = State(initialValue: task.startDate ?? Date())
        _currentDueDate = State(initialValue: task.dueDate)
        _currentLocationId = State(initialValue: task.locationId)
        _currentProjectId = State(initialValue: task.projectId)
        _currentProjectName = State(initialValue: task.projectName)
        _permCanEdit = State(initialValue: task.assigneeCanEdit)
        _permCanComplete = State(initialValue: task.assigneeCanComplete)
        _permCanLeave = State(initialValue: task.assigneeCanLeave)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if task.parentTaskId != nil {
                    parentBreadcrumb.padding(.bottom, 8)
                }
                titleCreatedByMetadataContainer.padding(.bottom, 20)
                participantsSection.padding(.bottom, 24)
                directionsAndFilesSection.padding(.bottom, 24)
                TaskStepsSection(task: task, viewModel: viewModel) { child in
                    navigatingChildTask = child
                }
                .padding(.bottom, 100)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissKeyboardOnTap()
        .background(Color(.systemGroupedBackground))
        .overlay(alignment: .bottomTrailing) {
            chatFab.padding(.trailing, 16).padding(.bottom, 24)
        }
        .background { hiddenNavigationLinks }
        .navigationDestination(item: $creatorProfileUser) { user in
            ProfileView(user: user)
                .onDisappear { creatorProfileUser = nil }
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
        .onAppear {
            Task { await viewModel.loadTaskData(for: task) }
            Task { await promoteUpcomingIfStartPassed() }
            if ProjectManager.shared.projects.isEmpty {
                Task { await ProjectManager.shared.loadProjects() }
            }
            // Don’t overwrite draft schedule/location when returning from a child screen (e.g. add participants)
            // while there are unsaved edits — `task` still reflects the last saved server state.
            if !hasPendingEdits {
                applyTaskSnapshotToLocalState()
            }
        }
        .onChange(of: task.id) { _, _ in
            userRemovedStartDate = false
            applyTaskSnapshotToLocalState()
        }
        .onChange(of: viewModel.progressPercent) { newVal in
            if newVal == 100 && task.status != .completed {
                showCompletePrompt = true
            }
        }
        .onChange(of: viewModel.delegateSuccessMessage) { msg in
            if msg != nil { onTaskUpdate?() }
        }
        .onDisappear {
            if shouldRefreshParentOnDisappear {
                onTaskUpdate?()
                shouldRefreshParentOnDisappear = false
            }
        }
        .refreshable { await viewModel.loadTaskData(for: task) }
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
                    currentProjectName = ProjectManager.shared.getProject(by: projectId)?.name
                    currentLocationId = locationId
                    showScheduleLocationTreePicker = false
                    Task { @MainActor in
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
                        try await TaskService.shared.completeTask(id: task.id, hoursLogged: nil)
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

// MARK: - Content Sections
private extension TaskDetailSheet {

    var parentBreadcrumb: some View {
        Button {
            if let parent = viewModel.parentTask {
                navigatingParentTask = parent
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                Image(systemName: "list.bullet.indent")
                    .font(.system(size: 11, weight: .semibold))
                Text(viewModel.parentTask?.title ?? "Parent Task")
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

    var titleSection: some View {
        TextField("Task title", text: $editableTitle, axis: .vertical)
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.primary)
            .focused($titleFocused)
            .submitLabel(.done)
            .onSubmit { titleFocused = false }
            .disabled(!viewModel.canEditTask(task) || isSavingEdits)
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
            if viewModel.canEditTask(task) {
                Button {
                    if canAddParticipants { showAddParticipants = true } else { showAddParticipantsBlockedAlert = true }
                } label: {
                    Text(assignedToRowLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            } else {
                Text(assignedToRowLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)
            }
        }
    }

    /// Shown on the assigned-to row (name, or call-to-action to open add participants).
    private var assignedToRowLabel: String {
        if let name = task.assignedFullName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        if task.assignedTo != nil {
            return "Assigned"
        }
        return "Add people"
    }

    var titleCreatedByMetadataContainer: some View {
        VStack(alignment: .leading, spacing: 12) {
            titleSection
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            createdBySection
            assignedToSection
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            scheduleLocationMetadataStrip
            Divider()
                .background(Color(.separator))
                .opacity(0.45)
            metadataStrip
            spacetimeContext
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
                        ForEach(FezerTaskStatus.allCases, id: \.self) { s in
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

    @ViewBuilder
    var spacetimeContext: some View {
        let hasSpatial = task.spatialLabel != nil
        let hasTemporal = task.temporalLabel != nil

        if hasSpatial || hasTemporal {
            HStack(spacing: 12) {
                if let spatial = task.spatialLabel {
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                        Text(spatial)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                if let temporal = task.temporalLabel {
                    HStack(spacing: 5) {
                        Image(systemName: task.isOverdue ? "exclamationmark.circle.fill" : "clock.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(task.temporalColor)
                        Text(temporal)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(task.temporalColor)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )
        }
    }

    private func savePermissions() {
        pendingSave?.cancel()
        let snapshot = PermissionSnapshot(
            canEdit: permCanEdit,
            canComplete: permCanComplete,
            canLeave: permCanLeave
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
            canLeave: snapshot.canLeave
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

    var directionsAndFilesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("Provide specifics")
                TextField("Provide specifics", text: $editableDescription, axis: .vertical)
                    .font(.body)
                    .foregroundColor(.primary)
                    .focused($descriptionFocused)
                    .lineLimit(1...30)
                    .onChange(of: descriptionFocused) { focused in
                        if !focused { saveDescriptionIfChanged() }
                    }
                    .disabled(!viewModel.canEditTask(task))
            }

            Divider()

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
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    var participantsSection: some View {
        TaskDetailParticipantsSection(
            task: task,
            viewModel: viewModel,
            onAddParticipants: {
                if canAddParticipants { showAddParticipants = true } else { showAddParticipantsBlockedAlert = true }
            },
            selectedParticipantForProfile: $participantToShowProfile,
            onManagePermissions: { showPermissionsSheet = true },
            onLeaveTask: { showLeaveConfirmation = true }
        )
        .sheet(isPresented: $showPermissionsSheet) {
            ParticipantPermissionsSheet(
                task: task,
                canManage: viewModel.canManageParticipantPermissions(task),
                canEdit: $permCanEdit,
                canComplete: $permCanComplete,
                canLeave: $permCanLeave,
                onSave: { savePermissions() },
                onDone: { await flushPendingPermissionSaves() },
                onCollaboratorPermissionsSave: { collaboratorId, e, c, l in
                    viewModel.scheduleCollaboratorPermissionsSave(
                        for: task,
                        collaboratorId: collaboratorId,
                        canEdit: e,
                        canComplete: c,
                        canLeave: l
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
        }
    }

    var statusColor: Color {
        switch currentStatus {
        case .upcoming: return .blue
        case .active: return .green
        case .completed: return .green
        case .onHold: return .orange
        case .cancelled: return .red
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

// MARK: - Task Detail Participants Section (expandable)
private struct TaskDetailParticipantsSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    let onAddParticipants: () -> Void
    @Binding var selectedParticipantForProfile: TaskParticipant?
    let onManagePermissions: () -> Void
    let onLeaveTask: () -> Void

    init(
        task: TaskDetailed,
        viewModel: TaskDetailViewModel,
        onAddParticipants: @escaping () -> Void,
        selectedParticipantForProfile: Binding<TaskParticipant?>,
        onManagePermissions: @escaping () -> Void,
        onLeaveTask: @escaping () -> Void
    ) {
        self.task = task
        self.viewModel = viewModel
        self.onAddParticipants = onAddParticipants
        _selectedParticipantForProfile = selectedParticipantForProfile
        self.onManagePermissions = onManagePermissions
        self.onLeaveTask = onLeaveTask
    }

    @StateObject private var vm = TaskParticipantsViewModel()
    @State private var isExpanded = false
    @State private var selectedParticipant: TaskParticipant?

    private var canManagePermissions: Bool {
        viewModel.canManageParticipantPermissions(task) && !vm.participants.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text("PARTICIPANTS")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .kerning(0.5)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                if canManagePermissions {
                    Button { onManagePermissions() } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.blue)
                    }
                }
                Button { onAddParticipants() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.blue)
                }
            }

            if vm.isLoading {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.9).tint(.blue)
                    Text("Loading participants...")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            } else if vm.participants.isEmpty {
                Text("No participants yet")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                if isExpanded {
                    VStack(spacing: 8) {
                        ForEach(vm.participants) { participant in
                            TaskDetailParticipantCard(participant: participant) {
                                selectedParticipant = participant
                            }
                        }
                        if viewModel.canLeaveTask(task) {
                            Button(role: .destructive) {
                                onLeaveTask()
                            } label: {
                                HStack {
                                    Image(systemName: "arrow.right.circle")
                                    Text("Leave Task")
                                }
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.red.opacity(0.1))
                                )
                            }
                            .padding(.top, 4)
                        }
                    }
                } else {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isExpanded = true }
                    } label: {
                        HStack(spacing: -6) {
                            ForEach(vm.participants.prefix(8)) { participant in
                                ParticipantAvatarView(participant: participant, size: 34)
                                    .overlay(Circle().stroke(Color(.systemGroupedBackground), lineWidth: 2))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .onAppear { Task { await vm.load(taskId: task.id) } }
        .confirmationDialog("Contact \(selectedParticipant?.displayName ?? "")", isPresented: Binding(
            get: { selectedParticipant != nil },
            set: { if !$0 { selectedParticipant = nil } }
        ), titleVisibility: .visible) {
            if let p = selectedParticipant {
                if let email = p.email, !email.isEmpty {
                    Button("Email") {
                        if let url = URL(string: "mailto:\(email)") {
                            UIApplication.shared.open(url)
                        }
                        selectedParticipant = nil
                    }
                }
                if let phone = p.phoneNumber, !phone.isEmpty {
                    Button("Call") {
                        let tel = phone.filter { $0.isNumber || $0 == "+" }
                        if let url = URL(string: "tel:\(tel)") {
                            UIApplication.shared.open(url)
                        }
                        selectedParticipant = nil
                    }
                }
                if p.userId != nil {
                    Button("View Profile") {
                        selectedParticipantForProfile = p
                        selectedParticipant = nil
                    }
                }
                Button("Cancel", role: .cancel) { selectedParticipant = nil }
            }
        }
    }
}

private struct ParticipantAvatarView: View {
    let participant: TaskParticipant
    var size: CGFloat = 44

    private var initials: String {
        let parts = participant.displayName.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(participant.displayName.prefix(2)).uppercased().isEmpty ? "?" : String(participant.displayName.prefix(2)).uppercased()
    }

    var body: some View {
        Group {
            if let url = participant.avatarUrl, !url.isEmpty {
                AsyncImageView(url: url, size: size, cornerRadius: size / 2)
            } else {
                Circle()
                    .fill(Color.blue.opacity(0.15))
                    .frame(width: size, height: size)
                    .overlay(
                        Text(initials)
                            .font(.system(size: size * 0.4, weight: .bold))
                            .foregroundColor(.blue)
                    )
            }
        }
    }
}

private struct TaskDetailParticipantCard: View {
    let participant: TaskParticipant
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ParticipantAvatarView(participant: participant, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(participant.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                    if let email = participant.email {
                        Text(email).font(.caption).foregroundColor(.secondary)
                    }
                    if let phone = participant.phoneNumber, !phone.isEmpty {
                        Text(phone).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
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
                Button(action: { saveAllPendingEdits() }) {
                    if isSavingEdits {
                        ProgressView()
                    } else {
                        Text("Save").fontWeight(.semibold)
                    }
                }
                .disabled(isSavingEdits)
            }
        } else {
            ToolbarItem(placement: .navigationBarTrailing) {
                moreMenu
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
                let invite = try await TaskShareService.shared.createInvite(taskId: task.id)
                let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
                if let url = URL(string: base)?.appendingPathComponent("invite").appendingPathComponent(invite.token) {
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
                    showLeaveConfirmation = true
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
        NavigationView {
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
        NavigationView {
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

// MARK: - Navigation Links & Chat FAB
private extension TaskDetailSheet {

    var hiddenNavigationLinks: some View {
        Group {
            NavigationLink(
                destination: Group {
                    if let child = navigatingChildTask {
                        TaskDetailSheet(task: child, onTaskUpdate: {
                            Task { await viewModel.reloadChildTasks(for: task) }
                            onTaskUpdate?()
                        })
                    }
                },
                isActive: Binding(
                    get: { navigatingChildTask != nil },
                    set: { if !$0 { navigatingChildTask = nil } }
                )
            ) { EmptyView() }

            NavigationLink(
                destination: Group {
                    if let parent = navigatingParentTask {
                        TaskDetailSheet(task: parent, onTaskUpdate: onTaskUpdate)
                    }
                },
                isActive: Binding(
                    get: { navigatingParentTask != nil },
                    set: { if !$0 { navigatingParentTask = nil } }
                )
            ) { EmptyView() }

            NavigationLink(isActive: $showGallery) {
                AttachmentsGalleryView(
                    viewModel: viewModel,
                    attachments: viewModel.taskAttachments,
                    initialIndex: initialGalleryIndex
                )
            } label: { EmptyView() }

            NavigationLink(isActive: $showChatView) {
                TaskChatFullScreenView(task: task, viewModel: viewModel)
            } label: { EmptyView() }

            NavigationLink(isActive: $showAddParticipants) {
                AddParticipantsSheet(task: task) {
                    Task { await viewModel.loadCollaborators(for: task) }
                }
            } label: { EmptyView() }

            if let p = participantToShowProfile, let uid = p.userId {
                NavigationLink(
                    destination: ProfileView(user: User(id: uid, email: p.email ?? "", role: .user)),
                    isActive: Binding(
                        get: { participantToShowProfile != nil },
                        set: { if !$0 { participantToShowProfile = nil } }
                    )
                ) { EmptyView() }
            }
        }
    }

    var chatFab: some View {
        Button { showChatView = true } label: {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 52, height: 52)
                .background(Color.blue)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .accessibilityLabel("Chat")
    }
}

// MARK: - Creator Profile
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
}

// MARK: - Task snapshot → local editor state
private extension TaskDetailSheet {

    /// Replaces local draft fields from `task`. Avoid calling while `hasPendingEdits` is true on `onAppear`
    /// (popping back from navigation would otherwise clear unsaved due date, location, etc.).
    func applyTaskSnapshotToLocalState() {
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
        applyStatusDerivedFromStartDate()
    }
}

// MARK: - Promote Upcoming → Active
private extension TaskDetailSheet {

    /// When an upcoming task's start date/time has arrived, promote to active.
    func promoteUpcomingIfStartPassed() async {
        guard task.status == .upcoming, let start = task.startDate, start <= Date() else { return }
        do {
            try await TaskService.shared.setTaskStatus(taskId: task.id, status: .active)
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
            updated.startDate = currentStartDate
            updated.dueDate = currentDueDate
            updated.locationId = currentLocationId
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
            try await TaskService.shared.setTaskProject(taskId: task.id, projectId: projectId)
            await MainActor.run {
                currentProjectId = projectId
                currentProjectName = projectId.flatMap { ProjectManager.shared.getProject(by: $0)?.name }
            }
            onTaskUpdate?()
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }
}

// MARK: - Full-screen Attachments Gallery
struct AttachmentsGalleryView: View {
    let viewModel: TaskDetailViewModel
    let attachments: [TaskAttachment]
    let initialIndex: Int

    @State private var selection: Int
    @State private var resolvedURLs: [String: URL] = [:]

    init(viewModel: TaskDetailViewModel, attachments: [TaskAttachment], initialIndex: Int) {
        self.viewModel = viewModel
        self.attachments = attachments
        self.initialIndex = min(max(0, initialIndex), attachments.count > 0 ? attachments.count - 1 : 0)
        _selection = State(initialValue: self.initialIndex)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if attachments.isEmpty {
                    Text("No attachments").foregroundColor(.secondary)
                } else {
                    TabView(selection: $selection) {
                        ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                            AttachmentPage(attachment: attachment, url: resolvedURLs[attachment.filePath])
                                .tag(index)
                                .task { await resolveURL(for: attachment) }
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
                if !attachments.isEmpty {
                    Text("\(selection + 1) / \(attachments.count)")
                        .font(.caption).padding(6)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                            GalleryThumbnailCell(attachment: attachment, url: resolvedURLs[attachment.filePath], isSelected: index == selection)
                                .onTapGesture { selection = index }
                                .task { await resolveURL(for: attachment) }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(.regularMaterial)
            }
        }
        .navigationTitle(currentTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let attachment = currentAttachment {
                    Button(action: { viewModel.downloadAttachment(attachment) }) {
                        Image(systemName: "arrow.down.circle")
                    }
                }
            }
        }
    }

    private var currentAttachment: TaskAttachment? {
        guard attachments.indices.contains(selection) else { return nil }
        return attachments[selection]
    }

    private var currentTitle: String {
        if let a = currentAttachment { return a.fileName }
        return "Attachments"
    }

    private func resolveURL(for attachment: TaskAttachment) async {
        if resolvedURLs[attachment.filePath] != nil { return }
        if let url = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { resolvedURLs[attachment.filePath] = url }
        }
    }
}

private struct AttachmentPage: View {
    let attachment: TaskAttachment
    let url: URL?

    private var isImage: Bool { isImageType(attachment.fileType) }
    private var isPDF: Bool { attachment.fileType.lowercased().contains("pdf") }

    var body: some View {
        Group {
            if isImage {
                ZoomableRemoteImage(url: url)
            } else if isPDF, let url = url {
                StandardizedPDFPreview(url: url, fileName: attachment.fileName)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "doc").font(.system(size: 60)).foregroundColor(.gray)
                    Text("Preview not available").font(.headline).foregroundColor(.secondary)
                    if let url = url { Button("Open in Safari") { UIApplication.shared.open(url) } }
                }
                .padding()
            }
        }
        .background(Color(.systemBackground))
    }
}

private struct GalleryThumbnailCell: View {
    let attachment: TaskAttachment
    let url: URL?
    let isSelected: Bool
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Color(.systemGray5))
                    .task { await load() }
                    .onAppear { Task { await load() } }
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
        )
    }

    private func load() async {
        guard let url = url else { return }
        let thumb = await AttachmentPreviewCache.shared.thumbnail(for: attachment, previewURL: url, targetSize: CGSize(width: 56, height: 56))
        if let thumb = thumb {
            await MainActor.run { image = thumb }
        }
    }
}

// MARK: - File Type Helpers
private func isImageType(_ fileType: String) -> Bool {
    let t = fileType.lowercased()
    if t.contains("image") { return true }
    return t.contains("public.jpeg")
        || t.contains("public.png")
        || t.contains("public.heic")
        || t.contains("public.heif")
        || t.contains("public.tiff")
        || t.contains("com.microsoft.bmp")
        || t.contains("com.compuserve.gif")
}

// MARK: - BlurView
import UIKit
struct BlurView: UIViewRepresentable {
    var style: UIBlurEffect.Style = .systemMaterial
    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {}
}

// MARK: - RoundedCorner
struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - ImagePicker
struct ImagePicker: UIViewControllerRepresentable {
    enum Source { case camera, photoLibrary }
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void

    init(sourceType: Source, onImagePicked: @escaping (UIImage) -> Void) {
        switch sourceType {
        case .camera:
            self.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        case .photoLibrary:
            self.sourceType = .photoLibrary
        }
        self.onImagePicked = onImagePicked
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(parent: ImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImagePicked(image) }
            picker.dismiss(animated: true)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    }
}

// MARK: - Participant Permissions Sheet

/// Shows all participants grouped by Owner, Assignee, Collaborators. Creator or assignee (with edit) can manage permissions.
struct ParticipantPermissionsSheet: View {
    let task: TaskDetailed
    let canManage: Bool
    @Binding var canEdit: Bool
    @Binding var canComplete: Bool
    @Binding var canLeave: Bool
    var onSave: () -> Void
    var onDone: () async -> Void
    /// Persists `task_collaborators` row (`id`, then flags).
    var onCollaboratorPermissionsSave: (UUID, Bool, Bool, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = TaskParticipantsViewModel()
    /// Local edits on top of server-backed `TaskParticipant` collaborator flags.
    @State private var collaboratorPermissionOverrides: [UUID: CollaboratorPerms] = [:]

    private struct CollaboratorPerms: Equatable {
        var canEdit: Bool
        var canComplete: Bool
        var canLeave: Bool
    }

    private var owners: [TaskParticipant] {
        vm.participants.filter { $0.role == .owner }
    }

    private var assignees: [TaskParticipant] {
        guard let assignedId = task.assignedTo, task.createdBy != assignedId else { return [] }
        return vm.participants.filter { $0.userId == assignedId }
    }

    private var collaborators: [TaskParticipant] {
        vm.participants.filter { p in
            p.role != .owner && p.userId != task.assignedTo
        }
    }

    var body: some View {
        NavigationView {
            Group {
                if vm.isLoading && vm.participants.isEmpty {
                    VStack(spacing: 16) {
                        ProgressView().scaleEffect(1.2).tint(.blue)
                        Text("Loading participants...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if vm.participants.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "person.2")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("No participants yet")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        if !owners.isEmpty {
                            Section {
                                ForEach(owners) { participant in
                                    participantRow(participant, subtitle: "Full control")
                                }
                            } header: {
                                Text("Owner")
                                    .font(.headline)
                            }
                        }

                        if !assignees.isEmpty {
                            Section {
                                ForEach(assignees) { participant in
                                    participantRow(participant)
                                    assigneePermissionToggles
                                }
                            } header: {
                                Text("Assignee")
                                    .font(.headline)
                            }
                        }

                        if !collaborators.isEmpty {
                            Section {
                                ForEach(collaborators) { participant in
                                    participantRow(participant)
                                    if canManage && participant.managedCollaboratorPermissions {
                                        collaboratorPermissionToggles(participant: participant)
                                    }
                                }
                            } header: {
                                Text("Collaborators")
                                    .font(.headline)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Manage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Task {
                            await onDone()
                            dismiss()
                        }
                    }
                }
            }
            .task { await vm.load(taskId: task.id) }
            .refreshable { await vm.load(taskId: task.id) }
            .onChange(of: vm.participants) { participants in
                let validIds = Set(participants.map(\.id))
                collaboratorPermissionOverrides = collaboratorPermissionOverrides.filter { validIds.contains($0.key) }
            }
        }
    }

    private func participantRow(_ participant: TaskParticipant, subtitle: String? = nil) -> some View {
        HStack(spacing: 12) {
            ParticipantAvatarView(participant: participant, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(participant.displayName)
                    .font(.headline)
                if let s = subtitle {
                    Text(s)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
    }

    private var assigneePermissionToggles: some View {
        Group {
            Toggle(isOn: $canEdit) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Edit")
                        Text("Edit title, description, and fields")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "pencil")
                }
            }
            .tint(.blue)
            .onChange(of: canEdit) { _ in onSave() }

            Toggle(isOn: $canComplete) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Complete")
                        Text("Mark the task as complete")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle")
                }
            }
            .tint(.blue)
            .onChange(of: canComplete) { _ in onSave() }

            Toggle(isOn: $canLeave) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Leave")
                        Text("Unassign themselves from the task")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "arrow.right.circle")
                }
            }
            .tint(.blue)
            .onChange(of: canLeave) { _ in onSave() }
        }
    }

    private func baselineCollaboratorPerms(for participant: TaskParticipant) -> CollaboratorPerms {
        CollaboratorPerms(
            canEdit: participant.collaboratorCanEdit ?? false,
            canComplete: participant.collaboratorCanComplete ?? true,
            canLeave: participant.collaboratorCanLeave ?? true
        )
    }

    private func collabBinding(participant: TaskParticipant, keyPath: WritableKeyPath<CollaboratorPerms, Bool>) -> Binding<Bool> {
        let rowId = participant.id
        let baseline = baselineCollaboratorPerms(for: participant)
        return Binding(
            get: { collaboratorPermissionOverrides[rowId]?[keyPath: keyPath] ?? baseline[keyPath: keyPath] },
            set: { newVal in
                var p = collaboratorPermissionOverrides[rowId] ?? baseline
                p[keyPath: keyPath] = newVal
                collaboratorPermissionOverrides[rowId] = p
                onCollaboratorPermissionsSave(rowId, p.canEdit, p.canComplete, p.canLeave)
            }
        )
    }

    @ViewBuilder
    private func collaboratorPermissionToggles(participant: TaskParticipant) -> some View {
        Group {
            Toggle(isOn: collabBinding(participant: participant, keyPath: \.canEdit)) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Edit")
                        Text("Edit title, description, and fields")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "pencil")
                }
            }
            .tint(.blue)

            Toggle(isOn: collabBinding(participant: participant, keyPath: \.canComplete)) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Complete")
                        Text("Mark the task as complete")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle")
                }
            }
            .tint(.blue)

            Toggle(isOn: collabBinding(participant: participant, keyPath: \.canLeave)) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can Leave")
                        Text("Remove themselves from this task")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "arrow.right.circle")
                }
            }
            .tint(.blue)
        }
    }
}
