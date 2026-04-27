import SwiftUI

/// Full-height **Who** surface inside the expanded Plan sheet (above the timeline / action strip).
struct PlanExpandedWhoView: View {
    let task: Obj
    let participants: [TaskParticipant]
    let isLoading: Bool
    /// Task timeline events (same feed as Plan history) — used to show **work session starts** to everyone involved.
    let events: [Evt]
    let eventsLoaded: Bool
    var onClose: () -> Void
    var onReload: () async -> Void = {}

    /// Back + add-person hit targets (slightly larger than default bar items).
    private static let planHeaderCircleDiameter: CGFloat = 32
    /// Shrinks only the switch; labels stay readable (see `permissionToggleRow`).
    private static let planPermissionSwitchScale: CGFloat = 0.74
    /// Layout box for scaled switch so `scaleEffect` doesn’t reserve full system toggle width.
    private static let planPermissionSwitchSlotWidth: CGFloat = 42
    private static let planPermissionSwitchSlotHeight: CGFloat = 28

    @ObservedObject private var authManager = AuthManager.shared
    @Environment(\.colorScheme) private var colorScheme

    @State private var showAddPeople = false
    @State private var removalConfirming: TaskParticipant?
    @State private var removalIsAssignee = false
    @State private var busy = false

    /// Expanded participant rows (by `userId`); default none — permissions + directions stay collapsed.
    @State private var expandedPermissionUserIds: Set<UUID> = []
    @State private var directionsDraft: [UUID: String] = [:]
    @State private var savingDirectionsFor: UUID?
    @FocusState private var directionsFocusedUserId: UUID?

    /// Participant (non-creator) asked creator for permissions via notification; keys are `Store.TaskPermissionRequestKind.rawValue`.
    @State private var sentTaskPermissionRequests: Set<String> = []
    @State private var showPermissionRequestOverlay = false
    @State private var permissionRequestKinds: [Store.TaskPermissionRequestKind] = []
    @State private var permissionRequestBatchBusy = false

    private static let planDisclosureCircleDiameter: CGFloat = 28
    /// Matches Plan pane accent (`PlanTaskDetailPager` tint).
    private let planAccent = Color(hex: "1D9E75")

    private var owner: TaskParticipant? {
        participants.first { $0.role == .owner }
    }

    /// Everyone except the task creator (lead + collaborators).
    private var nonOwnerParticipants: [TaskParticipant] {
        participants.filter { $0.role != .owner }
    }

    private var isCreator: Bool {
        guard let me = authManager.currentUser?.id,
              let created = task.createdBy else { return false }
        return me == created
    }

    /// Creator, or lead/collaborator with **add people** enabled.
    private var canManageTaskPeople: Bool {
        guard let me = authManager.currentUser?.id else { return false }
        if task.createdBy == me { return true }
        if task.assignedTo == me, task.assigneeCanInvite { return true }
        if let row = participants.first(where: { $0.userId == me }),
           row.managedCollaboratorPermissions,
           row.collaboratorCanInvite == true {
            return true
        }
        return false
    }

    /// Creator, lead, or collaborator — anyone who should see live work-session activity in Who.
    private var isInvolvedInTask: Bool {
        guard let me = authManager.currentUser?.id else { return false }
        if let created = task.createdBy, created == me { return true }
        return participants.contains { $0.userId == me }
    }

    private var sessionActivityRows: [PlanWorkSessionActivityBuilder.Row] {
        PlanWorkSessionActivityBuilder.activeRowsOnly(from: events)
    }

    private func isCurrentUserRow(_ p: TaskParticipant) -> Bool {
        guard let me = authManager.currentUser?.id, let uid = p.userId else { return false }
        return me == uid
    }

    var body: some View {
        VStack(spacing: 0) {
            headerWithCreator

            whoHeaderSeparator

            List {
                if isInvolvedInTask {
                    Section {
                        workSessionsListContent
                    } header: {
                        if eventsLoaded {
                            Text("Active now")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .tracking(0.4)
                                .textCase(.uppercase)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                                .padding(.bottom, 2)
                        }
                    }
                }

                if isLoading && participants.isEmpty {
                    Section {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                            .padding(.bottom, 8)
                    }
                } else if !nonOwnerParticipants.isEmpty {
                    Section {
                        ForEach(nonOwnerParticipants) { p in
                            participantListRow(p)
                                .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 10, trailing: 16))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    if isCreator, participantCanBeRemoved(p) {
                                        Button(role: .destructive) {
                                            removalConfirming = p
                                            removalIsAssignee = (p.role == .assignee)
                                        } label: {
                                            Label("Remove", systemImage: "trash.fill")
                                        }
                                    }
                                }
                        }
                    } header: {
                        Text("Also involved")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .tracking(0.4)
                            .textCase(.uppercase)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, isInvolvedInTask ? 2 : 4)
                            .padding(.bottom, 2)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if busy {
                Color.black.opacity(0.08)
                    .ignoresSafeArea()
                ProgressView()
                    .scaleEffect(1.1)
            }
        }
        .allowsHitTesting(!busy)
        .overlay {
            if showPermissionRequestOverlay {
                TaskPermissionRequestOverlay(
                    isPresented: $showPermissionRequestOverlay,
                    taskTitle: task.name,
                    availableKinds: permissionRequestKinds,
                    isSending: permissionRequestBatchBusy,
                    onSend: { kinds in
                        Task { await sendTaskPermissionRequests(kinds: kinds) }
                    }
                )
            }
        }
        .onChange(of: task.id) { _, _ in
            expandedPermissionUserIds = []
            directionsDraft = [:]
            sentTaskPermissionRequests = []
        }
        .sheet(isPresented: $showAddPeople) {
            NavigationStack {
                AddParticipantsSheet(task: task.asTaskDetailed()) {
                    Task {
                        await onReload()
                    }
                }
            }
        }
        .confirmationDialog(
            removalDialogTitle,
            isPresented: Binding(
                get: { removalConfirming != nil },
                set: { if !$0 { removalConfirming = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let p = removalConfirming {
                    Task { await performRemoval(p, isAssignee: removalIsAssignee) }
                }
                removalConfirming = nil
            }
            Button("Cancel", role: .cancel) {
                removalConfirming = nil
            }
        } message: {
            Text(removalDialogMessage)
        }
    }

    private var removalDialogTitle: String {
        removalIsAssignee ? "Remove as lead?" : "Remove from task?"
    }

    private var removalDialogMessage: String {
        removalIsAssignee
            ? "They will no longer be assigned as lead."
            : "They will lose access to this task."
    }

    private func participantCanBeRemoved(_ p: TaskParticipant) -> Bool {
        if p.role == .assignee {
            return p.userId != task.createdBy
        }
        return p.managedCollaboratorPermissions
    }

    // MARK: - Header (back left · creator centered · add circle right when creator)

    private var headerWithCreator: some View {
        ZStack(alignment: .center) {
            HStack(spacing: 0) {
                planBackButton
                Spacer(minLength: 0)
                if canManageTaskPeople {
                    addPersonCircleButton
                } else {
                    Color.clear
                        .frame(width: Self.planHeaderCircleDiameter, height: 1)
                        .accessibilityHidden(true)
                }
            }
            creatorHeaderCluster
                .padding(.horizontal, 8)
        }
        .frame(maxWidth: .infinity)
    }

    private var addPersonCircleButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showAddPeople = true
        } label: {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.blue)
                .frame(width: Self.planHeaderCircleDiameter, height: Self.planHeaderCircleDiameter)
                .background(
                    Circle()
                        .fill(planBackBackground)
                        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.12 : 0.07), radius: 2, x: 0, y: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a person")
    }

    private var whoHeaderSeparator: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
            .frame(height: 1)
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
    }

    // MARK: - Work sessions (who started / who is active — visible to all involved)

    @ViewBuilder
    private var workSessionsListContent: some View {
        if !eventsLoaded {
            ProgressView()
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else if sessionActivityRows.isEmpty {
            Text("No one is working on this task right now.")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.top, 4)
                .padding(.bottom, 8)
                .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 8, trailing: 4))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            ForEach(sessionActivityRows) { row in
                WhoSessionStartRow(
                    row: row,
                    participant: row.actorId.flatMap { uid in participants.first { $0.userId == uid } },
                    displayName: displayNameForActor(row.actorId),
                    planAccent: planAccent,
                    colorScheme: colorScheme
                )
                .listRowInsets(EdgeInsets(top: 6, leading: 4, bottom: 6, trailing: 4))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
    }

    private func displayNameForActor(_ userId: UUID?) -> String {
        guard let userId else { return "Someone" }
        if let p = participants.first(where: { $0.userId == userId }) {
            return p.displayName
        }
        return "Someone"
    }

    @ViewBuilder
    private var creatorHeaderCluster: some View {
        if let o = owner {
            HStack(alignment: .center, spacing: 12) {
                ParticipantAvatarView(participant: o, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(o.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .multilineTextAlignment(.leading)
                    Text(TaskParticipant.Role.owner.displayName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.blue.opacity(0.12)))
                }
            }
        } else if let name = task.creatorFullName, !name.isEmpty {
            HStack(alignment: .center, spacing: 12) {
                personFallbackAvatar(name: name, accent: .blue)
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .multilineTextAlignment(.leading)
            }
        } else {
            Text("N/A")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private var planBackButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onClose()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(planBackForeground)
                .frame(width: Self.planHeaderCircleDiameter, height: Self.planHeaderCircleDiameter)
                .background(
                    Circle()
                        .fill(planBackBackground)
                        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.12 : 0.07), radius: 2, x: 0, y: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back to plan")
    }

    private var planBackBackground: Color {
        if colorScheme == .light {
            return Color(white: 0.88)
        }
        return Color(.systemBackground)
    }

    private var planBackForeground: Color {
        if colorScheme == .light {
            return Color(white: 0.18)
        }
        return Color.primary
    }

    // MARK: - List rows (swipe to remove when creator)

    private func participantListRow(_ p: TaskParticipant) -> some View {
        nonOwnerParticipantRow(p)
    }

    private func nonOwnerParticipantRow(_ p: TaskParticipant) -> some View {
        let uid = p.userId
        let expanded = uid.map { expandedPermissionUserIds.contains($0) } ?? false
        let showDisclosure = isCreator && uid != nil

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ParticipantAvatarView(participant: p, size: p.role == .assignee ? 44 : 40)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(p.displayName)
                            .font(.system(size: 16, weight: .semibold))
                        Spacer(minLength: 4)
                        if showDisclosure, let u = uid {
                            disclosureChevronCircle(expanded: expanded) {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                toggleParticipantExpanded(u)
                            }
                        }
                    }
                    participantRoleBadge(p)
                }
            }

            if !isCreator {
                readOnlyParticipantPermissions(p)
                permissionRequestActionsIfNeeded(p)
            }

            if isCreator, uid != nil, expanded {
                VStack(alignment: .leading, spacing: 12) {
                    if p.role == .assignee {
                        assigneePermissionToggles
                    } else if p.managedCollaboratorPermissions {
                        collaboratorPermissionToggles(p)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Match `listRowInsets` so the disclosure panel is as wide as the scroll view.
                .padding(.leading, -4)
                .padding(.trailing, -16)
            }

            if let u = uid {
                if isCreator {
                    participantDirectionsSection(participant: p, userId: u)
                } else if isInvolvedInTask {
                    participantDirectionsReadOnly(participant: p, userId: u)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Same persisted text as the creator’s editor — visible to every involved person.
    @ViewBuilder
    private func participantDirectionsReadOnly(participant: TaskParticipant, userId: UUID) -> some View {
        let raw = task.participantDirections(for: userId) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(alignment: .leading, spacing: 6) {
            Text("Directions")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            if trimmed.isEmpty {
                Text("\(directionsSubjectFirstName(participant)) has not received directions yet.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(trimmed)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    @ViewBuilder
    private func participantRoleBadge(_ p: TaskParticipant) -> some View {
        if p.role == .assignee {
            Label(TaskParticipant.Role.assignee.displayName, systemImage: "person.crop.circle.badge.checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.orange)
        } else {
            Text(p.role.displayName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.purple)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.purple.opacity(0.12)))
        }
    }

    @ViewBuilder
    private func readOnlyParticipantPermissions(_ p: TaskParticipant) -> some View {
        if p.role == .assignee {
            assigneeTaskPermissionLine
        } else if p.managedCollaboratorPermissions {
            VStack(alignment: .leading, spacing: 8) {
                collaboratorPermLabel("Can edit task details", on: p.collaboratorCanEdit == true)
                collaboratorPermLabel("Can leave the task", on: p.collaboratorCanLeave == true)
                collaboratorPermLabel("Can add people", on: p.collaboratorCanInvite == true)
            }
            .padding(.leading, 4)
        }
    }

    @ViewBuilder
    private func permissionRequestActionsIfNeeded(_ p: TaskParticipant) -> some View {
        if !isCurrentUserRow(p) {
            EmptyView()
        } else if p.role == .assignee {
            assigneePermissionRequestRow()
        } else if p.managedCollaboratorPermissions {
            collaboratorPermissionRequestRow(p)
        } else {
            EmptyView()
        }
    }

    private func assigneeRequestableKinds() -> [Store.TaskPermissionRequestKind] {
        var kinds: [Store.TaskPermissionRequestKind] = []
        if !task.assigneeCanEdit { kinds.append(.canEditTaskDetails) }
        if !task.assigneeCanLeave { kinds.append(.canLeaveTask) }
        if !task.assigneeCanInvite { kinds.append(.canInviteParticipants) }
        return kinds.filter { !sentTaskPermissionRequests.contains($0.rawValue) }
    }

    private func collaboratorRequestableKinds(_ p: TaskParticipant) -> [Store.TaskPermissionRequestKind] {
        var kinds: [Store.TaskPermissionRequestKind] = []
        if !(p.collaboratorCanEdit == true) { kinds.append(.canEditTaskDetails) }
        if !(p.collaboratorCanLeave == true) { kinds.append(.canLeaveTask) }
        if !(p.collaboratorCanInvite == true) { kinds.append(.canInviteParticipants) }
        return kinds.filter { !sentTaskPermissionRequests.contains($0.rawValue) }
    }

    @ViewBuilder
    private func assigneePermissionRequestRow() -> some View {
        let kinds = assigneeRequestableKinds()
        if kinds.isEmpty {
            EmptyView()
        } else {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                permissionRequestKinds = kinds
                showPermissionRequestOverlay = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Request permissions")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(planAccent)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func collaboratorPermissionRequestRow(_ p: TaskParticipant) -> some View {
        let kinds = collaboratorRequestableKinds(p)
        if kinds.isEmpty {
            EmptyView()
        } else {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                permissionRequestKinds = kinds
                showPermissionRequestOverlay = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Request permissions")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(planAccent)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func sendTaskPermissionRequests(kinds: [Store.TaskPermissionRequestKind]) async {
        guard let me = authManager.currentUser?.id,
              let creatorId = task.createdBy,
              me != creatorId else { return }
        let rawName = authManager.currentUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = rawName.isEmpty ? (authManager.currentUser?.email ?? "Someone") : rawName

        await MainActor.run { permissionRequestBatchBusy = true }
        do {
            try await Store.shared.requestTaskPermissionChanges(
                taskId: task.id,
                taskTitle: task.name,
                creatorId: creatorId,
                requesterId: me,
                requesterDisplayName: name,
                kinds: kinds
            )
            await MainActor.run {
                for k in kinds { sentTaskPermissionRequests.insert(k.rawValue) }
                permissionRequestBatchBusy = false
                showPermissionRequestOverlay = false
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } catch {
            await MainActor.run {
                permissionRequestBatchBusy = false
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    private func disclosureChevronCircle(expanded: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(planBackForeground)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .frame(width: Self.planDisclosureCircleDiameter, height: Self.planDisclosureCircleDiameter)
            .background(
                Circle()
                    .fill(planBackBackground)
                    .shadow(color: Color.black.opacity(colorScheme == .light ? 0.12 : 0.07), radius: 2, x: 0, y: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Collapse details" : "Expand details")
    }

    private func toggleParticipantExpanded(_ uid: UUID) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            if expandedPermissionUserIds.contains(uid) {
                expandedPermissionUserIds.remove(uid)
            } else {
                expandedPermissionUserIds.insert(uid)
            }
        }
    }

    private func directionsDirty(userId: UUID) -> Bool {
        let saved = (task.participantDirections(for: userId) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let draftRaw = directionsDraft[userId] ?? task.participantDirections(for: userId) ?? ""
        let draft = draftRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        return draft != saved
    }

    /// First word of display name, for short empty-state copy.
    private func directionsSubjectFirstName(_ participant: TaskParticipant) -> String {
        let raw = participant.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return "They" }
        return raw.split(separator: " ").first.map(String.init) ?? raw
    }

    private func participantDirectionsSection(participant: TaskParticipant, userId: UUID) -> some View {
        let showSaveControl = directionsFocusedUserId == userId || directionsDirty(userId: userId)
        let draftRaw = directionsDraft[userId] ?? task.participantDirections(for: userId) ?? ""
        let trimmed = draftRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        let showEmptyState = trimmed.isEmpty && directionsFocusedUserId != userId
        let directionsMinHeight: CGFloat = 52

        return ZStack(alignment: .topLeading) {
            TextEditor(text: directionsBinding(userId: userId))
                .font(.system(size: 14, weight: .medium))
                .scrollContentBackground(.hidden)
                .frame(minHeight: directionsMinHeight, maxHeight: 120)
                .padding(.trailing, showSaveControl ? 40 : 4)
                .padding(.vertical, 4)
                .padding(.horizontal, 4)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.04))
                )
                .focused($directionsFocusedUserId, equals: userId)

            if showEmptyState {
                Text("\(directionsSubjectFirstName(participant)) has not received directions yet.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: directionsMinHeight - 8, alignment: .topLeading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        directionsFocusedUserId = userId
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Add directions")
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if showSaveControl {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    Task { await saveParticipantDirections(for: userId) }
                } label: {
                    Group {
                        if savingDirectionsFor == userId {
                            ProgressView()
                                .scaleEffect(0.85)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24))
                        }
                    }
                    .foregroundStyle(planAccent)
                    .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .disabled(savingDirectionsFor == userId)
                .accessibilityLabel("Save directions")
                .padding(.trailing, 4)
                .padding(.bottom, 2)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.88), value: showSaveControl)
    }

    private func directionsBinding(userId: UUID) -> Binding<String> {
        Binding(
            get: {
                if let d = directionsDraft[userId] { return d }
                return task.participantDirections(for: userId) ?? ""
            },
            set: { directionsDraft[userId] = $0 }
        )
    }

    private func saveParticipantDirections(for userId: UUID) async {
        let raw = directionsDraft[userId] ?? task.participantDirections(for: userId) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        await MainActor.run { savingDirectionsFor = userId }
        do {
            try await Store.shared.saveTaskParticipantDirections(
                taskId: task.id,
                participantUserId: userId,
                text: trimmed.isEmpty ? nil : trimmed
            )
            await MainActor.run { _ = directionsDraft.removeValue(forKey: userId) }
            await onReload()
        } catch {
            await MainActor.run { UINotificationFeedbackGenerator().notificationOccurred(.error) }
        }
        await MainActor.run { savingDirectionsFor = nil }
    }

    private enum AssigneePermKind { case edit, leave, invite }

    private var assigneePermissionToggles: some View {
        VStack(alignment: .leading, spacing: 8) {
            permissionToggleRow(title: "Can edit task details", isOn: assigneeToggle(.edit))
            permissionToggleRow(title: "Can leave the task", isOn: assigneeToggle(.leave))
            permissionToggleRow(title: "Can add people", isOn: assigneeToggle(.invite))
        }
    }

    /// Full-size label; only the switch is scaled (`scaleEffect` does not shrink layout on its own).
    private func permissionToggleRow(title: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            ZStack(alignment: .center) {
                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .controlSize(.mini)
                    .scaleEffect(Self.planPermissionSwitchScale)
            }
            .frame(width: Self.planPermissionSwitchSlotWidth, height: Self.planPermissionSwitchSlotHeight)
            .accessibilityLabel(title)
        }
    }

    private func assigneeToggle(_ kind: AssigneePermKind) -> Binding<Bool> {
        Binding(
            get: {
                switch kind {
                case .edit: return task.assigneeCanEdit
                case .leave: return task.assigneeCanLeave
                case .invite: return task.assigneeCanInvite
                }
            },
            set: { newValue in
                Task { await persistAssigneePermission(kind, value: newValue) }
            }
        )
    }

    private func persistAssigneePermission(_ kind: AssigneePermKind, value: Bool) async {
        guard var obj = try? await Store.shared.object(id: task.id) else { return }
        switch kind {
        case .edit: obj.assigneeCanEdit = value
        case .leave: obj.assigneeCanLeave = value
        case .invite: obj.assigneeCanInvite = value
        }
        obj.updatedAt = .now
        busy = true
        defer { busy = false }
        do {
            try await Store.shared.update(obj)
            await onReload()
        } catch {}
    }

    private var assigneeTaskPermissionLine: some View {
        HStack(spacing: 8) {
            permissionCapsule("Edit", on: task.assigneeCanEdit)
            permissionCapsule("Leave", on: task.assigneeCanLeave)
            permissionCapsule("Add people", on: task.assigneeCanInvite)
        }
        .font(.system(size: 10, weight: .semibold))
    }

    private func permissionCapsule(_ label: String, on: Bool) -> some View {
        Text("\(label): \(on ? "Yes" : "No")")
            .foregroundStyle(on ? Color.blue : Color.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(on ? Color.blue.opacity(0.12) : Color.secondary.opacity(0.08))
            )
    }

    private enum CollabPermKind { case edit, leave, invite }

    private func collaboratorPermissionToggles(_ p: TaskParticipant) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            permissionToggleRow(title: "Can edit task details", isOn: collaboratorToggle(p, kind: .edit))
            permissionToggleRow(title: "Can leave the task", isOn: collaboratorToggle(p, kind: .leave))
            permissionToggleRow(title: "Can add people", isOn: collaboratorToggle(p, kind: .invite))
        }
    }

    private func collaboratorToggle(_ p: TaskParticipant, kind: CollabPermKind) -> Binding<Bool> {
        Binding(
            get: {
                switch kind {
                case .edit: return p.collaboratorCanEdit ?? false
                case .leave: return p.collaboratorCanLeave ?? true
                case .invite: return p.collaboratorCanInvite ?? false
                }
            },
            set: { newValue in
                Task { await persistCollaboratorPermission(p, kind: kind, value: newValue) }
            }
        )
    }

    private func persistCollaboratorPermission(_ p: TaskParticipant, kind: CollabPermKind, value: Bool) async {
        var canEdit = p.collaboratorCanEdit ?? false
        let canComplete = p.collaboratorCanComplete ?? true
        var canLeave = p.collaboratorCanLeave ?? true
        var canInvite = p.collaboratorCanInvite ?? false
        switch kind {
        case .edit: canEdit = value
        case .leave: canLeave = value
        case .invite: canInvite = value
        }
        busy = true
        defer { busy = false }
        do {
            try await Store.shared.updateCollaboratorPermissions(
                p.id,
                canEdit: canEdit,
                canComplete: canComplete,
                canLeave: canLeave,
                canInvite: canInvite
            )
            await onReload()
        } catch {}
    }

    private func collaboratorPermLabel(_ title: String, on: Bool) -> some View {
        Label {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: on ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(on ? Color.green : Color.secondary)
                .font(.system(size: 16, weight: .semibold))
        }
    }

    private func personFallbackAvatar(name: String, accent: Color, size: CGFloat = 44) -> some View {
        AsyncImageView(
            url: nil,
            size: size,
            cornerRadius: size / 2,
            initials: AvatarInitials.fromDisplayName(name),
            initialsTextColor: accent,
            initialsFill: AnyShapeStyle(accent.opacity(0.15))
        )
    }

    private func performRemoval(_ p: TaskParticipant, isAssignee: Bool) async {
        guard let me = authManager.currentUser?.id else { return }
        busy = true
        defer { busy = false }
        do {
            if isAssignee {
                try await Store.shared.unassignTask(task.id, by: me)
            } else {
                try await Store.shared.removeCollaborator(p.id)
            }
            await onReload()
        } catch {}
    }
}

// MARK: - Work session activity (Who panel)

private struct WhoSessionStartRow: View {
    let row: PlanWorkSessionActivityBuilder.Row
    let participant: TaskParticipant?
    let displayName: String
    let planAccent: Color
    let colorScheme: ColorScheme

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let p = participant {
                ParticipantAvatarView(participant: p, size: 40)
            } else {
                WhoSessionStartRow.fallbackAvatar(name: displayName, accent: planAccent, size: 40)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(displayName)
                        .font(.system(size: 15, weight: .semibold))
                    Spacer(minLength: 8)
                    statusBadge
                }
                if let note = row.start.content?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                    Text(note)
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let path = row.start.photoUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty {
                    WhoSessionStartPhotoThumb(storagePath: path, tint: planAccent)
                }
                Text("Started \(WhoSessionStartRow.relativeLabel(for: row.start.occurredAt))")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.04))
        )
    }

    @ViewBuilder
    private var statusBadge: some View {
        if row.end == nil {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text("\(Self.formatElapsed(from: row.start.occurredAt, to: ctx.date)) active")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(planAccent)
            }
        } else if let h = row.end?.hoursLoggedValue {
            Text(String(format: "%.2f h logged", h))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        } else {
            Text("Ended")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private static func relativeLabel(for date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }

    private static func formatElapsed(from start: Date, to now: Date) -> String {
        let interval = max(0, now.timeIntervalSince(start))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        if m > 0 {
            return String(format: "%dm %02ds", m, s)
        }
        return String(format: "%ds", s)
    }

    private static func fallbackAvatar(name: String, accent: Color, size: CGFloat) -> some View {
        AsyncImageView(
            url: nil,
            size: size,
            cornerRadius: size / 2,
            initials: AvatarInitials.fromDisplayName(name),
            initialsTextColor: accent,
            initialsFill: AnyShapeStyle(accent.opacity(0.15))
        )
    }
}

private struct WhoSessionStartPhotoThumb: View {
    let storagePath: String
    let tint: Color
    @State private var urlString: String?

    var body: some View {
        AsyncImageView(
            url: urlString,
            size: 56,
            cornerRadius: 8,
            initials: nil,
            initialsTextColor: tint,
            initialsFill: AnyShapeStyle(tint.opacity(0.12))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .task(id: storagePath) {
            urlString = await PlanHistoryAttachmentURLResolver.bestURLString(for: storagePath)
        }
    }
}
