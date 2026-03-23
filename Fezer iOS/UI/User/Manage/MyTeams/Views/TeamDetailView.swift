import SwiftUI
import Supabase

struct TeamDetailView: View {
    @StateObject private var teamManager = TeamManager.shared
    @StateObject private var userManager = UserManagementService.shared
    @ObservedObject private var permissions = PermissionEngine.shared

    let team: Team

    @State private var isEditing = false
    @State private var name: String
    @State private var description: String
    @State private var isSaving = false
    @State private var showingDeleteAlert = false
    @State private var showingAddMember = false
    @State private var showingAddActions = false
    @State private var showingManualAdd = false
    @State private var allUsers: [User] = []
    private var availableUsers: [User] {
        let memberUserIds = Set(teamMembers.map { $0.userId })
        return allUsers.filter { !memberUserIds.contains($0.id) }
    }
    @State private var isLoadingUsers = false
    @State private var companies: [Company] = []
    @State private var isLoadingCompanies = false
    @State private var selectedCompanyId: UUID?
    @State private var projectAssignments: [ProjectTeamAssignment] = []
    @State private var isLoadingProjects = false
    @State private var activeSessions: [UUID: ClockInSession] = [:]
    @State private var teamTasks: [TaskDetailed] = []
    @State private var isLoadingClockIn = false
    @State private var isLoadingTasks = false
    @State private var projectNames: [UUID: String] = [:]

    init(team: Team) {
        self.team = team
        _name = State(initialValue: team.name)
        _description = State(initialValue: team.description ?? "")
        _selectedCompanyId = State(initialValue: team.companyId)
    }

    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasChanges: Bool {
        name != team.name ||
        description != (team.description ?? "") ||
        selectedCompanyId != team.companyId
    }

    private var teamMembers: [TeamMember] {
        teamManager.teamMembers[team.id] ?? []
    }

    /// Use manager's team for display so edits are reflected immediately without full reload.
    private var currentTeam: Team {
        teamManager.getTeam(by: team.id) ?? team
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if isEditing {
                    editingForm
                } else {
                    overviewCard
                    clockedInSection
                    membersSection
                    teamTasksSection
                    projectsSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isEditing ? "Edit Team" : currentTeam.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if isEditing {
                    Button("Cancel") { cancelEditing() }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                if isEditing {
                    Button {
                        Task { await saveChanges() }
                    } label: {
                        if isSaving {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text("Save").fontWeight(.semibold)
                        }
                    }
                    .disabled(!isFormValid || !hasChanges || isSaving)
                } else {
                    Menu {
                        if permissions.can(.teamEdit, in: .team(id: team.id)) {
                            Button { isEditing = true } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                        }
                        if permissions.can(.teamManageMembers, in: .team(id: team.id)) {
                            Button { showingAddActions = true } label: {
                                Label("Add Member", systemImage: "person.badge.plus")
                            }
                        }
                        if permissions.can(.teamDelete, in: .team(id: team.id)) {
                            Divider()
                            Button(role: .destructive) { showingDeleteAlert = true } label: {
                                Label("Delete Team", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .confirmationDialog("Add team member", isPresented: $showingAddActions, titleVisibility: .visible) {
            Button("Enter manually") { showingManualAdd = true }
            Button("Link existing user") { showingAddMember = true }
            Button("Invite by email") { showingManualAdd = true }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete Team", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task {
                    let success = await teamManager.deleteTeam(id: team.id)
                    if success {}
                }
            }
        } message: {
            Text("Delete this team and all its assignments? This cannot be undone.")
        }
        .alert("Error", isPresented: $teamManager.showingError) {
            Button("OK") { teamManager.clearError() }
        } message: {
            Text(teamManager.errorMessage ?? "An error occurred")
        }
        .sheet(isPresented: $showingAddMember) {
            MemberQuickSelectSheet(teamId: team.id, users: availableUsers) {
                showingAddMember = false
            }
        }
        .sheet(isPresented: $showingManualAdd) {
            CreateAndAddUserSheet(teamId: team.id) { showingManualAdd = false }
        }
        .task {
            await loadTeamMembers()
            await loadAvailableUsers()
            await loadProjects()
            await loadCompanies()
            await loadActiveSessions()
            await loadTeamTasks()
        }
    }

    // MARK: - Overview Card

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let desc = currentTeam.description, !desc.isEmpty {
                Text(desc)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Image(systemName: "building.2")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(currentTeam.companyName ?? "No company")
                    .font(.subheadline)
                    .foregroundStyle(currentTeam.companyName == nil ? .tertiary : .primary)
            }

            Divider()

            HStack(spacing: 0) {
                statCell(teamMembers.count, "Members", .blue)
                statCell(projectAssignments.count, "Projects", .green)
            }
        }
        .orgCard()
    }

    private func statCell(_ value: Int, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Clocked In Section

    private var clockedInSection: some View {
        let clockedIn = teamMembers.compactMap { member -> (TeamMember, ClockInSession)? in
            guard let session = activeSessions[member.userId] else { return nil }
            return (member, session)
        }
        return VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(
                title: "Clocked In",
                count: clockedIn.count
            )
            if isLoadingClockIn {
                OrgEmptyState(icon: "clock", title: "Loading…", message: "")
            } else if clockedIn.isEmpty {
                OrgEmptyState(
                    icon: "clock.badge.checkmark",
                    title: "No one clocked in",
                    message: "Team members will appear here when they clock in."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(clockedIn.enumerated()), id: \.element.0.id) { index, item in
                        let (member, session) = item
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 8, height: 8)
                            AsyncImageView(url: member.fullAvatarUrl, size: 36, cornerRadius: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(member.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text(projectNames[session.projectId] ?? "Project")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                Text(elapsedString(since: session.clockInTime, now: ctx.date))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 8)
                        if index < clockedIn.count - 1 {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .orgCard()
            }
        }
    }

    private func elapsedString(since start: Date, now: Date) -> String {
        let interval = max(0, Int(now.timeIntervalSince(start)))
        let h = interval / 3600
        let m = (interval % 3600) / 60
        return String(format: "%d:%02d", h, m)
    }

    // MARK: - Members Section

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(
                title: "Members",
                count: teamMembers.count,
                action: permissions.can(.teamManageMembers, in: .team(id: team.id))
                    ? { showingAddMember = true }
                    : nil
            )

            if teamMembers.isEmpty {
                OrgEmptyState(
                    icon: "person.2",
                    title: "No members",
                    message: "Add members to this team.",
                    action: { showingAddMember = true },
                    actionLabel: "Add Member"
                )
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(teamMembers) { member in
                        memberCard(member)
                    }
                }
            }
        }
    }

    private func memberCard(_ member: TeamMember) -> some View {
        let user = allUsers.first { $0.id == member.userId }
        let userForProfile = user ?? User(
            id: member.userId,
            email: member.email ?? "",
            firstName: member.firstName,
            lastName: member.lastName,
            role: member.userRole ?? .user
        )

        return NavigationLink {
            ProfileView(user: userForProfile)
        } label: {
            VStack(spacing: 10) {
                if let user {
                    AsyncImageView(url: user.fullAvatarUrl, size: 40, cornerRadius: 20)
                        .overlay {
                            if member.role == .leader {
                                Circle()
                                    .stroke(Color.orange, lineWidth: 2)
                                    .frame(width: 42, height: 42)
                            }
                        }
                } else {
                    AsyncImageView(url: member.fullAvatarUrl, size: 40, cornerRadius: 20)
                        .overlay {
                            if member.role == .leader {
                                Circle()
                                    .stroke(Color.orange, lineWidth: 2)
                                    .frame(width: 42, height: 42)
                            }
                        }
                }

                VStack(spacing: 2) {
                    Text(user?.displayName ?? member.displayName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)

                    TeamRoleBadgeView(role: member.role)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Team Tasks Section

    private var teamTasksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(title: "Tasks", count: teamTasks.count)

            if isLoadingTasks {
                OrgEmptyState(icon: "checklist", title: "Loading…", message: "")
            } else if teamTasks.isEmpty {
                OrgEmptyState(
                    icon: "checklist",
                    title: "No tasks",
                    message: "Tasks assigned to team members will appear here."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(teamTasks.prefix(10).enumerated()), id: \.element.id) { index, task in
                        let assigneeName = task.assignedTo.flatMap { uid in
                            teamMembers.first { $0.userId == uid }?.displayName ?? allUsers.first { $0.id == uid }?.displayName
                        } ?? "Unassigned"
                        NavigationLink {
                            TaskDetailSheet(task: task)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(statusColor(for: task.status))
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                    Text(assigneeName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let due = task.dueDate {
                                    Text(due, style: .date)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        if index < min(9, teamTasks.count - 1) {
                            Divider().padding(.leading, 32)
                        }
                    }
                }
                .orgCard()
                if teamTasks.count > 10 {
                    Text("+ \(teamTasks.count - 10) more")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func statusColor(for status: FezerTaskStatus) -> Color {
        switch status {
        case .completed: return .green
        case .active: return .blue
        case .upcoming: return .orange
        case .onHold: return .gray
        case .cancelled: return .gray
        }
    }

    // MARK: - Projects Section

    private var projectsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(title: "Projects", count: projectAssignments.count)

            if isLoadingProjects {
                OrgEmptyState(icon: "hammer", title: "Loading…", message: "")
            } else if projectAssignments.isEmpty {
                OrgEmptyState(
                    icon: "hammer",
                    title: "No projects",
                    message: "Assigned projects will appear here."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(projectAssignments.enumerated()), id: \.element.id) { index, assignment in
                        HStack(spacing: 12) {
                            Image(systemName: "hammer.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                                .frame(width: 20)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(assignment.projectName ?? "Project")
                                    .font(.subheadline.weight(.medium))
                                Text("Since \(assignment.assignedAt, style: .date)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()
                        }
                        .padding(.vertical, 8)

                        if index < projectAssignments.count - 1 {
                            Divider().padding(.leading, 32)
                        }
                    }
                }
                .orgCard()
            }
        }
    }

    // MARK: - Editing Form

    private var editingForm: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Team Name")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("Enter team name", text: $name)
                    .font(.body)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Description")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("Enter description (optional)", text: $description, axis: .vertical)
                    .font(.body)
                    .padding(12)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .lineLimit(3...6)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Company")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                if isLoadingCompanies {
                    HStack(spacing: 8) {
                        ProgressView().scaleEffect(0.8)
                        Text("Loading…").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Picker("Company", selection: $selectedCompanyId) {
                        Text("None").tag(nil as UUID?)
                        ForEach(companies) { company in
                            Text(company.name).tag(company.id as UUID?)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }
            }
        }
        .orgCard()
    }

    // MARK: - Actions

    private func cancelEditing() {
        name = team.name
        description = team.description ?? ""
        selectedCompanyId = team.companyId
        isEditing = false
    }

    private func saveChanges() async {
        isSaving = true

        var updatedTeam = team
        updatedTeam.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedTeam.description = description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil
            : description.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedTeam.companyId = selectedCompanyId
        updatedTeam.companyName = selectedCompanyId.flatMap { cid in companies.first { $0.id == cid }?.name }

        let success = await teamManager.updateTeam(updatedTeam)
        isSaving = false

        if success {
            isEditing = false
            NotificationCenter.default.post(
                name: NotificationNames.teamDidUpdate,
                object: nil,
                userInfo: ["teamId": updatedTeam.id.uuidString]
            )
        }
    }

    // MARK: - Data Loading

    private func loadTeamMembers() async {
        await teamManager.loadTeamMembers(for: team.id)
    }

    private func loadAvailableUsers() async {
        isLoadingUsers = true
        do {
            allUsers = try await userManager.fetchAllUsers()
        } catch {
            allUsers = []
        }
        isLoadingUsers = false
    }

    private func loadProjects() async {
        isLoadingProjects = true
        do {
            projectAssignments = try await TeamSupabaseService.shared.fetchProjectsForTeam(teamId: team.id)
        } catch {
            projectAssignments = []
        }
        isLoadingProjects = false
    }

    private func loadCompanies() async {
        isLoadingCompanies = true
        do {
            companies = try await CompanySupabaseService.shared.fetchCompanies()
        } catch {
            companies = []
        }
        isLoadingCompanies = false
    }

    private func loadActiveSessions() async {
        let userIds = teamMembers.map(\.userId)
        guard !userIds.isEmpty else {
            activeSessions = [:]
            return
        }
        isLoadingClockIn = true
        do {
            activeSessions = try await ClockInOutSupabaseService.shared.fetchActiveSessionsForUsers(userIds: userIds)
            let projectIds = Set(activeSessions.values.map(\.projectId))
            for pid in projectIds {
                if projectNames[pid] == nil,
                   let project = await ProjectManager.shared.getProject(by: pid) {
                    projectNames[pid] = project.name
                }
            }
        } catch {
            activeSessions = [:]
        }
        isLoadingClockIn = false
    }

    private func loadTeamTasks() async {
        let userIds = teamMembers.map(\.userId)
        guard !userIds.isEmpty else {
            teamTasks = []
            return
        }
        isLoadingTasks = true
        do {
            teamTasks = try await TaskService.shared.fetchTasksAssignedToUsers(userIds, includeCompleted: false)
        } catch {
            teamTasks = []
        }
        isLoadingTasks = false
    }
}

// MARK: - Member Quick Select Sheet

private struct MemberQuickSelectSheet: View {
    let teamId: UUID
    let users: [User]
    var onDismiss: () -> Void

    @State private var selectedIds: Set<UUID> = []
    @State private var defaultRole: TeamRole = .member
    @State private var searchText = ""
    @State private var positionFilter: String? = nil
    @State private var isSaving = false
    @StateObject private var teamManager = TeamManager.shared

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Picker("Role", selection: $defaultRole) {
                    ForEach(TeamRole.allCases, id: \.self) { role in
                        Text(role.displayName).tag(role)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                HStack(spacing: 12) {
                    OrgSearchBar(text: $searchText, placeholder: "Search")
                    Menu {
                        Button("All Positions") { positionFilter = nil }
                        let positions = Set(users.compactMap { $0.position }).sorted()
                        ForEach(positions, id: \.self) { pos in
                            Button(pos) { positionFilter = pos }
                        }
                    } label: {
                        Image(systemName: positionFilter == nil
                              ? "line.3.horizontal.decrease.circle"
                              : "line.3.horizontal.decrease.circle.fill")
                            .font(.title3)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 4)

                List {
                    ForEach(users.filter { user in
                        (positionFilter == nil || (user.position?.localizedCaseInsensitiveContains(positionFilter!) ?? false)) &&
                        (searchText.isEmpty || user.displayName.localizedCaseInsensitiveContains(searchText) || user.email.localizedCaseInsensitiveContains(searchText))
                    }) { user in
                        Button {
                            if selectedIds.contains(user.id) {
                                selectedIds.remove(user.id)
                            } else {
                                selectedIds.insert(user.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(user.displayName)
                                        .font(.subheadline.weight(.medium))
                                    Text(user.position ?? user.role.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: selectedIds.contains(user.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedIds.contains(user.id) ? .blue : .secondary)
                                    .font(.title3)
                            }
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Add Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        if isSaving { ProgressView() } else { Text("Add (\(selectedIds.count))") }
                    }
                    .disabled(selectedIds.isEmpty || isSaving)
                }
            }
        }
    }

    private func save() {
        isSaving = true
        Task {
            for id in selectedIds {
                _ = await teamManager.addTeamMember(teamId: teamId, userId: id, role: defaultRole)
            }
            isSaving = false
            onDismiss()
        }
    }
}

// MARK: - Create And Add User Sheet

private struct CreateAndAddUserSheet: View {
    let teamId: UUID
    var onDismiss: () -> Void

    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var role: TeamRole = .member
    @State private var isSaving = false
    @State private var errorMessage: String?

    @StateObject private var userManager = UserManagementService.shared
    @StateObject private var teamManager = TeamManager.shared

    var body: some View {
        NavigationView {
            Form {
                Section("User Info") {
                    TextField("First name", text: $firstName)
                    TextField("Last name", text: $lastName)
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                }
                Section("Team Role") {
                    Picker("Role", selection: $role) {
                        ForEach(TeamRole.allCases, id: \.self) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                if let error = errorMessage {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Add Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { Task { await save() } } label: {
                        if isSaving { ProgressView() } else { Text("Create & Add") }
                    }
                    .disabled(!isValid || isSaving)
                }
            }
        }
    }

    private var isValid: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty &&
        email.contains("@") && email.contains(".")
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        do {
            let newUser = try await userManager.createUser(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                role: .user
            )
            _ = await teamManager.addTeamMember(teamId: teamId, userId: newUser.id, role: role)
            isSaving = false
            onDismiss()
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Search Bar (local fallback for sheets)

private struct SearchBar: View {
    @Binding var text: String
    var placeholder: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(8)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
