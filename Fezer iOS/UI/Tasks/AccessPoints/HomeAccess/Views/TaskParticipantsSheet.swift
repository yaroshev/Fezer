import SwiftUI

struct TaskParticipantsSheet: View {
    let task: TaskDetailed
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = TaskParticipantsViewModel()
    @State private var showAddParticipants = false
    @State private var participantToShowProfile: TaskParticipant?
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Participants")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Close") { dismiss() }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            showAddParticipants = true
                        } label: {
                            Image(systemName: "person.badge.plus")
                                .font(.title3)
                        }
                    }
                }
                .task { await vm.load(taskId: task.id) }
                .refreshable { await vm.load(taskId: task.id) }
        }
        .sheet(isPresented: $showAddParticipants) {
            NavigationStack {
                AddParticipantsSheet(task: task) {
                    Task { await vm.load(taskId: task.id) }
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
    }
    
    private var content: some View {
        Group {
            if vm.isLoading && vm.participants.isEmpty {
                loading
            } else if vm.participants.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if !vm.participants.isEmpty { participantsSection }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 16)
                }
                .background(Color(.systemGroupedBackground))
            }
        }
    }
    
    private var loading: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.2).tint(.blue)
            Text("Loading participants...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var empty: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2")
                .font(.system(size: 56))
                .foregroundColor(.gray)
            Text("No participants yet")
                .font(.title3)
                .fontWeight(.semibold)
            Text("Add people to collaborate on this task")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Button {
                showAddParticipants = true
            } label: {
                Label("Add Participants", systemImage: "person.badge.plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
    
    private var participantsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill")
                    .foregroundColor(.blue)
                Text("Participants (\(vm.participants.count))")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Button {
                    showAddParticipants = true
                } label: {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            ForEach(vm.participants) { participant in
                ParticipantRow(participant: participant) {
                    guard participant.userId != nil else { return }
                    participantToShowProfile = participant
                }
            }
        }
    }
}

// MARK: - Rows

private struct ParticipantRow: View {
    let participant: TaskParticipant
    let onProfileTap: () -> Void
    
    var body: some View {
        Button(action: onProfileTap) {
            HStack(spacing: 12) {
                AsyncImageView(
                    url: participant.avatarUrl,
                    size: 44,
                    cornerRadius: 22,
                    initials: AvatarInitials.fromDisplayName(participant.displayName),
                    initialsTextColor: .blue,
                    initialsFill: AnyShapeStyle(Color.blue.opacity(0.15))
                )
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(participant.displayName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        if participant.role == .assignee || participant.role == .owner {
                            Text(participant.role.displayName)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(participant.role == .assignee ? .orange : .blue)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(
                                        participant.role == .assignee
                                            ? Color.orange.opacity(0.12)
                                            : Color.blue.opacity(0.12)
                                    )
                                )
                        }
                    }
                    if let email = participant.email {
                        Text(email).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

// Removed invites UI per spec

// MARK: - ViewModel & Models (UI-only, integrate with services later)

@MainActor
final class TaskParticipantsViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var participants: [TaskParticipant] = []
    @Published var invites: [TaskInvite] = []
    
    var canManage: Bool { true }
    
    func load(taskId: UUID) async {
        isLoading = true
        do {
            async let collabsAsync = Store.shared.taskCollaborators(taskId: taskId)
            async let taskAsync = Store.shared.object(id: taskId)
            let collabs = try await collabsAsync
            let task = try? await taskAsync

            // Prepare user IDs we will need (V2: collaborator edges use subjectId = userId, targetId = taskId)
            var userIds: Set<UUID> = Set(collabs.map(\.subjectId))
            if let owner = task?.createdBy { userIds.insert(owner) }
            if let assignee = task?.assignedTo { userIds.insert(assignee) }

            let usersById: [UUID: User] = try await fetchUsers(for: Array(userIds))

            // Build participants list with deduplication by userId/email
            var uniqueUserIds: Set<UUID> = []
            var uniqueEmails: Set<String> = []
            var built: [TaskParticipant] = []

            if let ownerId = task?.createdBy, let ownerUser = usersById[ownerId] {
                uniqueUserIds.insert(ownerId)
                uniqueEmails.insert(ownerUser.email.lowercased())
                built.append(TaskParticipant(id: UUID(), userId: ownerId, displayName: ownerUser.displayName, email: ownerUser.email, phoneNumber: ownerUser.phoneNumber, avatarUrl: ownerUser.fullAvatarUrl, role: .owner, managedCollaboratorPermissions: false))
            }
            if let assigneeId = task?.assignedTo, assigneeId != task?.createdBy, let assigneeUser = usersById[assigneeId] {
                if !uniqueUserIds.contains(assigneeId) {
                    uniqueUserIds.insert(assigneeId)
                    uniqueEmails.insert(assigneeUser.email.lowercased())
                    built.append(TaskParticipant(id: UUID(), userId: assigneeId, displayName: assigneeUser.displayName, email: assigneeUser.email, phoneNumber: assigneeUser.phoneNumber, avatarUrl: assigneeUser.fullAvatarUrl, role: .assignee, managedCollaboratorPermissions: false))
                }
            }

            // Collaborators (edges)
            for collab in collabs {
                if uniqueUserIds.contains(collab.subjectId) { continue }
                let user = usersById[collab.subjectId]
                uniqueUserIds.insert(collab.subjectId)
                let emailLower = user?.email.lowercased()
                if let e = emailLower { uniqueEmails.insert(e) }
                built.append(TaskParticipant(
                    id: collab.id,
                    userId: collab.subjectId,
                    displayName: user?.displayName ?? "User",
                    email: user?.email,
                    phoneNumber: user?.phoneNumber,
                    avatarUrl: user?.fullAvatarUrl,
                    role: .editor,
                    managedCollaboratorPermissions: true,
                    collaboratorCanEdit: collab.collaboratorCanEdit,
                    collaboratorCanComplete: collab.collaboratorCanComplete,
                    collaboratorCanLeave: collab.collaboratorCanLeave,
                    collaboratorCanInvite: collab.collaboratorCanInvite
                ))
            }

            self.participants = built

            // Pending invites hidden per spec (V2: invite rows replaced by direct edge grants)
            self.invites = []
        } catch {
            // Ignore errors for now; keep UI empty
        }
        isLoading = false
    }
    
    func changeRole(_ participant: TaskParticipant, to role: TaskParticipant.Role) async {
        // Role management not implemented on backend yet
    }
    
    func remove(_ participant: TaskParticipant) async {
        do { try await Store.shared.removeCollaborator(participant.id) } catch {}
    }
    
    func resend(_ invite: TaskInvite) async {
        let items: [Any] = [invite.link]
        let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let root = scene.keyWindow?.rootViewController {
            root.present(av, animated: true)
        }
    }
    
    func copyLink(_ invite: TaskInvite) {
        UIPasteboard.general.string = invite.link
    }
    
    func revoke(_ invite: TaskInvite) async {
        do { try await Store.shared.removeCollaborator(invite.id) } catch {}
    }

    private func inviteLink(for token: String) -> String {
        let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
        return URL(string: base)?.appendingPathComponent("invite").appendingPathComponent(token).absoluteString ?? ""
    }

    private func fetchUsers(for ids: [UUID]) async throws -> [UUID: User] {
        var map: [UUID: User] = [:]
        try await withThrowingTaskGroup(of: (UUID, User?).self) { group in
            for id in Set(ids) {
                group.addTask {
                    let user = try? await Store.shared.lookupUser(id)
                    return (id, user)
                }
            }
            for try await (id, user) in group {
                if let u = user { map[id] = u }
            }
        }
        return map
    }
}

struct TaskParticipant: Identifiable, Hashable {
    enum Role: String, CaseIterable { case owner, assignee, editor, viewer
        var displayName: String {
            switch self { case .owner: return "Task Creator"; case .assignee: return "Lead"; case .editor: return "Editor"; case .viewer: return "Viewer" }
        }
    }
    let id: UUID
    let userId: UUID?
    let displayName: String
    let email: String?
    let phoneNumber: String?
    let avatarUrl: String?
    var role: Role
    /// True when this row maps to `api.task_collaborators` and granular toggles should sync to the backend.
    let managedCollaboratorPermissions: Bool
    let collaboratorCanEdit: Bool?
    let collaboratorCanComplete: Bool?
    let collaboratorCanLeave: Bool?
    let collaboratorCanInvite: Bool?

    init(
        id: UUID,
        userId: UUID?,
        displayName: String,
        email: String?,
        phoneNumber: String?,
        avatarUrl: String?,
        role: Role,
        managedCollaboratorPermissions: Bool = false,
        collaboratorCanEdit: Bool? = nil,
        collaboratorCanComplete: Bool? = nil,
        collaboratorCanLeave: Bool? = nil,
        collaboratorCanInvite: Bool? = nil
    ) {
        self.id = id
        self.userId = userId
        self.displayName = displayName
        self.email = email
        self.phoneNumber = phoneNumber
        self.avatarUrl = avatarUrl
        self.role = role
        self.managedCollaboratorPermissions = managedCollaboratorPermissions
        self.collaboratorCanEdit = collaboratorCanEdit
        self.collaboratorCanComplete = collaboratorCanComplete
        self.collaboratorCanLeave = collaboratorCanLeave
        self.collaboratorCanInvite = collaboratorCanInvite
    }
}

struct TaskInvite: Identifiable, Hashable {
    let id: UUID
    let targetDisplay: String
    let link: String
    let statusDisplay: String
}


