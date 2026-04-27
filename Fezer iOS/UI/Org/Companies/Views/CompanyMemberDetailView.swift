import SwiftUI

/// Detail view for a company member: full profile, assigned tasks, projects, permission requests.
struct CompanyMemberDetailView: View {
    let member: CompanyMember
    let company: Company

    @State private var tasks: [TaskDetailed] = []
    @State private var projectObjects: [Obj] = []
    @State private var isLoadingTasks = true
    @State private var isLoadingProjects = true
    @State private var managerMember: CompanyMember?
    @State private var directReportMembers: [CompanyMember] = []
    @State private var isLoadingReporting = true
    @State private var showingPermissionRequest = false
    @State private var permissionRequestSent = false
    @State private var selectedTask: TaskDetailed?
    @State private var targetMemberRole: OrgRole?
    @State private var showRemoveConfirm = false
    @State private var isRemoving = false
    @State private var removeError: String?

    @ObservedObject private var permissions = PermissionEngine.shared
    @Environment(\.dismiss) private var dismiss

    private var currentUserId: UUID? { AuthManager.shared.currentUser?.id }

    private var isOwner: Bool {
        permissions.isOwner(of: company.id)
    }

    private var canRemoveThisMember: Bool {
        guard isOwner,
              let me = currentUserId,
              member.userId != me,
              let role = targetMemberRole else { return false }
        return role != .owner
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                fullProfileCard
                reportingSection
                tasksSection
                projectsSection
                permissionSection
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(member.user.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if canRemoveThisMember {
                ToolbarItem(placement: .primaryAction) {
                    Button(role: .destructive) {
                        showRemoveConfirm = true
                    } label: {
                        Label("Remove", systemImage: "person.fill.xmark")
                    }
                    .disabled(isRemoving)
                }
            }
        }
        .task {
            await loadMemberRole()
            await loadData()
        }
        .refreshable {
            await loadMemberRole()
            await loadData()
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
            Task { await loadTasksOnly() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.notificationsFeedChanged)) { _ in
            Task { await loadProjectsOnly() }
        }
        .navigationDestination(item: $selectedTask) { task in
            TaskDetailSheet(task: task, showsModalDismissButton: false)
        }
        .alert("Remove from organization?", isPresented: $showRemoveConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                Task { await removeMember() }
            }
        } message: {
            Text("\(member.user.displayName) will lose access to \(company.name).")
        }
        .alert("Could not remove member", isPresented: Binding(get: { removeError != nil }, set: { if !$0 { removeError = nil } })) {
            Button("OK", role: .cancel) { removeError = nil }
        } message: {
            if let removeError { Text(removeError) }
        }
    }

    // MARK: - Profile (read-only, full context)

    private var reportingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(title: "Reporting", count: nil)

            if isLoadingReporting {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 12)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Answers to")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                        if let mgr = managerMember {
                            NavigationLink {
                                CompanyMemberDetailView(member: mgr, company: company)
                            } label: {
                                HStack(spacing: 10) {
                                    AsyncImageView(url: mgr.user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                    Text(mgr.user.displayName)
                                        .font(.subheadline.weight(.medium))
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("No manager set")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("People who answer to them")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text("\(directReportMembers.count)")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.tertiary)
                        }
                        if directReportMembers.isEmpty {
                            Text("None")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(directReportMembers) { m in
                                NavigationLink {
                                    CompanyMemberDetailView(member: m, company: company)
                                } label: {
                                    HStack(spacing: 10) {
                                        AsyncImageView(url: m.user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                        Text(m.user.displayName)
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private var fullProfileCard: some View {
        let u = member.user
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                AsyncImageView(url: u.fullAvatarUrl, size: 88, cornerRadius: 44)
                VStack(alignment: .leading, spacing: 6) {
                    Text(u.displayName)
                        .font(.title2.weight(.semibold))
                    Text(u.email)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let pos = member.positionName, !pos.isEmpty {
                        Label(pos, systemImage: "person.text.rectangle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else if let p = u.position, !p.isEmpty {
                        Label(p, systemImage: "person.text.rectangle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let phone = u.phoneNumber, !phone.isEmpty {
                profileRow(icon: "phone.fill", title: "Phone", value: phone)
            }
            if let dept = u.department, !dept.isEmpty {
                profileRow(icon: "building.2", title: "Department", value: dept)
            }
            if let companyName = u.companyName, !companyName.isEmpty {
                profileRow(icon: "briefcase.fill", title: "Company", value: companyName)
            }
            if let bio = u.bio, !bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Bio")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(bio)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func profileRow(icon: String, title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                Text(value)
                    .font(.subheadline)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Tasks (assignee only)

    private var activeTaskCount: Int {
        tasks.filter {
            $0.status != .completed && $0.status != .cancelled && $0.status != .onHold
        }.count
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                OrgSectionHeader(title: "Tasks", count: tasks.count)
                if !isLoadingTasks, !tasks.isEmpty {
                    Text("\(activeTaskCount) active")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if isLoadingTasks {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 24)
            } else if tasks.isEmpty {
                OrgEmptyState(
                    icon: "checkmark.circle",
                    title: "No assigned tasks",
                    message: "No tasks in this organization are assigned to \(member.user.firstName ?? member.user.displayName)."
                )
                .padding(.vertical, 16)
            } else {
                VStack(spacing: 0) {
                    let preview = Array(tasks.prefix(5))
                    ForEach(preview) { task in
                        Button {
                            selectedTask = task
                        } label: {
                            taskRow(task)
                        }
                        .buttonStyle(.plain)

                        if task.id != preview.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }

                    if tasks.count > 5 {
                        Text("\(tasks.count - 5) more in full list")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }

                    NavigationLink {
                        MemberAssignedTasksView(
                            userId: member.userId,
                            orgId: company.id,
                            displayName: member.user.displayName
                        )
                    } label: {
                        HStack {
                            Text("See all assigned tasks")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.top, 12)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func taskRow(_ task: TaskDetailed) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(statusColor(for: task.status))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                if let due = task.dueDate {
                    Text(due.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(task.status.displayName)
                .font(.caption2)
                .foregroundStyle(statusColor(for: task.status))
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
    }

    private func statusColor(for status: FezerTaskStatus) -> Color {
        switch status {
        case .active: return .blue
        case .upcoming: return .orange
        case .completed: return .green
        case .onHold: return .yellow
        case .cancelled: return .red
        case .pendingCompletionReview: return .teal
        }
    }

    // MARK: - Projects

    private var projectsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OrgSectionHeader(title: "Projects", count: projectObjects.count)

            Text("Projects where they have assigned work in this organization.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if isLoadingProjects {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 24)
            } else if projectObjects.isEmpty {
                OrgEmptyState(
                    icon: "hammer",
                    title: "No projects",
                    message: "No tasks in this organization are assigned to them yet."
                )
                .padding(.vertical, 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(projectObjects, id: \.id) { obj in
                        if let p = Project(obj: obj) {
                            NavigationLink {
                                ProjectDetailsView(project: p)
                                    .environmentObject(ProjectDetailsMapChromeBridge.inactive)
                            } label: {
                                projectObjRow(obj)
                            }
                            .buttonStyle(.plain)

                            if obj.id != projectObjects.last?.id {
                                Divider().padding(.leading, 36)
                            }
                        }
                    }
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func projectObjRow(_ obj: Obj) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "hammer.fill")
                .font(.caption)
                .foregroundStyle(.green)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(obj.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                if let loc = obj.meta.string("location"), !loc.isEmpty {
                    Text(loc)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private var permissionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Permissions")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            VStack(spacing: 0) {
                Button {
                    if permissionRequestSent {
                        showingPermissionRequest = true
                    } else {
                        sendPermissionRequest()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.body)
                            .foregroundStyle(.blue)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("View availability & time")
                                .font(.subheadline.weight(.medium))
                            Text(permissionRequestSent ? "Request sent" : "Request access to see their schedule")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if permissionRequestSent {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                }
                .buttonStyle(.plain)
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .alert("Request sent", isPresented: $showingPermissionRequest) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("\(member.user.displayName) will be notified. They can grant or deny access to their availability.")
        }
    }

    private func sendPermissionRequest() {
        permissionRequestSent = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func loadMemberRole() async {
        do {
            let rows = try await Store.shared.members(orgId: company.id)
            targetMemberRole = rows.first { $0.userId == member.userId }?.role
        } catch {
            targetMemberRole = nil
        }
    }

    private func loadData() async {
        async let t: () = loadTasksOnly()
        async let p: () = loadProjectsOnly()
        async let r: () = loadReportingOnly()
        _ = await (t, p, r)
    }

    private func loadTasksOnly() async {
        isLoadingTasks = true
        do {
            let objs = try await Store.shared.tasksAssignedToUser(
                userId: member.userId,
                orgId: company.id,
                includeCompleted: true,
                limit: 500
            )
            tasks = objs.map { $0.asTaskDetailed() }
        } catch {
            tasks = []
        }
        isLoadingTasks = false
    }

    private func loadProjectsOnly() async {
        isLoadingProjects = true
        do {
            projectObjects = try await Store.shared.projectsForUserFromAssignedTasks(
                userId: member.userId,
                orgId: company.id
            )
        } catch {
            projectObjects = []
        }
        isLoadingProjects = false
    }

    private func loadReportingOnly() async {
        isLoadingReporting = true
        defer { isLoadingReporting = false }
        do {
            let rows = try await Store.shared.members(orgId: company.id)
            var cms: [CompanyMember] = []
            for m in rows {
                if let u = try await Store.shared.lookupUser(m.userId) {
                    cms.append(CompanyMember(id: u.id, user: u, positionId: nil, positionName: nil))
                }
            }
            if let mgrId = try await Store.shared.managerUserId(subordinateId: member.userId, orgId: company.id) {
                managerMember = cms.first { $0.userId == mgrId }
            } else {
                managerMember = nil
            }
            let dr = try await Store.shared.directReportUserIds(managerId: member.userId, orgId: company.id)
            directReportMembers = dr.compactMap { id in cms.first { $0.userId == id } }
                .sorted { $0.user.displayName.localizedCaseInsensitiveCompare($1.user.displayName) == .orderedAscending }
        } catch {
            managerMember = nil
            directReportMembers = []
        }
    }

    private func removeMember() async {
        isRemoving = true
        defer { isRemoving = false }
        do {
            try await CompanySupabaseService.shared.removeMember(companyId: company.id, userId: member.userId)
            await MainActor.run {
                dismiss()
            }
        } catch {
            removeError = error.localizedDescription
        }
    }
}
