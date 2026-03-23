import SwiftUI

struct TaskParticipantsSheet: View {
    let task: TaskDetailed
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = TaskParticipantsViewModel()
    
    var body: some View {
        NavigationView {
            content
                .navigationTitle("Participants")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Close") { dismiss() }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink(destination: AddParticipantsSheet(task: task) {
                            Task { await vm.load(taskId: task.id) }
                        }) {
                            Image(systemName: "person.badge.plus")
                                .font(.title3)
                        }
                    }
                }
                .task { await vm.load(taskId: task.id) }
                .refreshable { await vm.load(taskId: task.id) }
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
            NavigationLink(destination: AddParticipantsSheet(task: task) {
                Task { await vm.load(taskId: task.id) }
            }) {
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
                NavigationLink(destination: AddParticipantsSheet(task: task) {
                    Task { await vm.load(taskId: task.id) }
                }) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            ForEach(vm.participants) { participant in
                ParticipantRow(participant: participant)
            }
        }
    }
}

// MARK: - Rows

private struct ParticipantRow: View {
    let participant: TaskParticipant
    
    var body: some View {
        NavigationLink(destination: {
            if let uid = participant.userId {
                ProfileView(user: User(id: uid, email: participant.email ?? "", role: .user))
            }
        }) {
            HStack(spacing: 12) {
                AsyncImageView(url: participant.avatarUrl, size: 44, cornerRadius: 22)
                VStack(alignment: .leading, spacing: 4) {
                    Text(participant.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    if let email = participant.email {
                        Text(email).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
        }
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
            async let collabsAsync = TaskShareService.shared.fetchCollaboratorsForTask(taskId: taskId)
            async let invitesAsync = TaskShareService.shared.fetchInvitesForTask(taskId: taskId)
            async let taskAsync = TaskService.shared.fetchTask(id: taskId)
            let collabs = try await collabsAsync
            let invitesRaw = try await invitesAsync
            let task = try? await taskAsync

            // Prepare user IDs we will need
            var userIds: Set<UUID> = Set(collabs.map { $0.userId })
            for uid in invitesRaw.compactMap({ $0.inviteeUserId }) { userIds.insert(uid) }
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
                    built.append(TaskParticipant(id: UUID(), userId: assigneeId, displayName: assigneeUser.displayName, email: assigneeUser.email, phoneNumber: assigneeUser.phoneNumber, avatarUrl: assigneeUser.fullAvatarUrl, role: .editor, managedCollaboratorPermissions: false))
                }
            }

            // Collaborators
            for collab in collabs {
                if uniqueUserIds.contains(collab.userId) { continue }
                let user = usersById[collab.userId]
                uniqueUserIds.insert(collab.userId)
                let emailLower = user?.email.lowercased()
                if let e = emailLower { uniqueEmails.insert(e) }
                built.append(TaskParticipant(
                    id: collab.id,
                    userId: collab.userId,
                    displayName: user?.displayName ?? "User",
                    email: user?.email,
                    phoneNumber: user?.phoneNumber,
                    avatarUrl: user?.fullAvatarUrl,
                    role: .editor,
                    managedCollaboratorPermissions: true,
                    collaboratorCanEdit: collab.canEdit,
                    collaboratorCanComplete: collab.canComplete,
                    collaboratorCanLeave: collab.canLeave
                ))
            }

            // Accepted invites by userId not yet in collaborators
            let acceptedUserIdsFromInvites: [UUID] = invitesRaw
                .filter { $0.status == .accepted }
                .compactMap { $0.inviteeUserId }
            for uid in acceptedUserIdsFromInvites where !uniqueUserIds.contains(uid) {
                if let u = usersById[uid] {
                    uniqueUserIds.insert(uid)
                    uniqueEmails.insert(u.email.lowercased())
                    built.append(TaskParticipant(id: UUID(), userId: uid, displayName: u.displayName, email: u.email, phoneNumber: u.phoneNumber, avatarUrl: u.fullAvatarUrl, role: .editor, managedCollaboratorPermissions: false))
                }
            }

            // Accepted invites without userId but with email
            let acceptedEmailsNeedingUsers: [String] = invitesRaw
                .filter { $0.status == .accepted && $0.inviteeUserId == nil }
                .compactMap { $0.inviteeEmail }
            for email in acceptedEmailsNeedingUsers {
                let lower = email.lowercased()
                if uniqueEmails.contains(lower) { continue }
                if let user = try await SupabaseService.shared.fetchUserByEmail(email) {
                    uniqueEmails.insert(user.email.lowercased())
                    built.append(TaskParticipant(id: UUID(), userId: user.id, displayName: user.displayName, email: user.email, phoneNumber: user.phoneNumber, avatarUrl: user.fullAvatarUrl, role: .editor, managedCollaboratorPermissions: false))
                }
            }

            self.participants = built

            // Pending invites hidden per spec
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
        do { try await TaskShareService.shared.removeCollaborator(collaboratorId: participant.id) } catch {}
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
        do { try await TaskShareService.shared.revokeInvite(inviteId: invite.id) } catch {}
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
                    let user = try? await SupabaseService.shared.fetchUserById(userId: id.uuidString)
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
    enum Role: String, CaseIterable { case owner, editor, viewer
        var displayName: String {
            switch self { case .owner: return "Owner"; case .editor: return "Editor"; case .viewer: return "Viewer" }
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
        collaboratorCanLeave: Bool? = nil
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
    }
}

struct TaskInvite: Identifiable, Hashable {
    let id: UUID
    let targetDisplay: String
    let link: String
    let statusDisplay: String
}


