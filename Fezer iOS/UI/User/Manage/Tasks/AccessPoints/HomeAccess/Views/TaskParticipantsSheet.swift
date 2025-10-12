import SwiftUI

struct TaskParticipantsSheet: View {
    let task: TaskDetailed
    @Environment(\.dismiss) private var dismiss
    @State private var showingAddParticipants = false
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
                        Button(action: { showingAddParticipants = true }) {
                            Image(systemName: "person.badge.plus")
                                .font(.title3)
                        }
                    }
                }
                .task { await vm.load(taskId: task.id) }
                .refreshable { await vm.load(taskId: task.id) }
                .sheet(isPresented: $showingAddParticipants) {
                    AddParticipantsSheet(task: task) {
                        Task { await vm.load(taskId: task.id) }
                    }
                }
        }
    }
    
    private var content: some View {
        Group {
            if vm.isLoading && vm.participants.isEmpty && vm.invites.isEmpty {
                loading
            } else if vm.participants.isEmpty && vm.invites.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if !vm.participants.isEmpty { participantsSection }
                        if !vm.invites.isEmpty { invitesSection }
                    }
                    .padding(.horizontal, 20)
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
            Button(action: { showingAddParticipants = true }) {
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
            }
            ForEach(vm.participants) { participant in
                ParticipantRow(participant: participant,
                                canManage: vm.canManage,
                                onRoleChange: { role in Task { await vm.changeRole(participant, to: role) } },
                                onRemove: { Task { await vm.remove(participant) } })
            }
        }
    }
    
    private var invitesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "envelope.open.fill")
                    .foregroundColor(.orange)
                Text("Pending Invites (\(vm.invites.count))")
                    .font(.system(size: 16, weight: .semibold))
            }
            ForEach(vm.invites) { invite in
                InviteRow(invite: invite,
                          onResend: { Task { await vm.resend(invite) } },
                          onCopy: { vm.copyLink(invite) },
                          onRevoke: { Task { await vm.revoke(invite) } })
            }
        }
    }
}

// MARK: - Rows

private struct ParticipantRow: View {
    let participant: TaskParticipant
    let canManage: Bool
    let onRoleChange: (TaskParticipant.Role) -> Void
    let onRemove: () -> Void
    
    @State private var showingRolePicker = false
    @State private var showingRemoveAlert = false
    
    private var roleColor: Color {
        switch participant.role {
        case .owner: return .purple
        case .editor: return .blue
        case .viewer: return .gray
        }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(LinearGradient(gradient: Gradient(colors: [.blue.opacity(0.8), .blue]), startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 44, height: 44)
                .overlay(Text(String(participant.displayName.prefix(1))).foregroundColor(.white).font(.system(size: 16, weight: .semibold)))
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(participant.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    Spacer()
                    Text(participant.role.displayName)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(roleColor)
                        .cornerRadius(4)
                }
                if let email = participant.email {
                    Text(email).font(.caption).foregroundColor(.secondary)
                }
            }
            
            if canManage {
                Menu {
                    Picker("Role", selection: .constant(participant.role)) {
                        ForEach(TaskParticipant.Role.allCases, id: \.self) { role in
                            Button(role.displayName) { onRoleChange(role) }
                        }
                    }
                    Button("Remove", role: .destructive) { showingRemoveAlert = true }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundColor(.secondary)
                        .padding(8)
                        .background(Color(.systemGray6))
                        .clipShape(Circle())
                }
                .alert("Remove participant?", isPresented: $showingRemoveAlert) {
                    Button("Remove", role: .destructive) { onRemove() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("They will lose access to this task.")
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

private struct InviteRow: View {
    let invite: TaskInvite
    let onResend: () async -> Void
    let onCopy: () -> Void
    let onRevoke: () async -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange)
                .frame(width: 44, height: 44)
                .overlay(Image(systemName: "envelope").foregroundColor(.white))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(invite.targetDisplay)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(invite.statusDisplay)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Menu {
                Button("Resend") { Task { await onResend() } }
                Button("Copy Link") { onCopy() }
                Button("Revoke", role: .destructive) { Task { await onRevoke() } }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundColor(.secondary)
                    .padding(8)
                    .background(Color(.systemGray6))
                    .clipShape(Circle())
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

// MARK: - ViewModel & Models (UI-only, integrate with services later)

@MainActor
final class TaskParticipantsViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var participants: [TaskParticipant] = []
    @Published var invites: [TaskInvite] = []
    
    var canManage: Bool { true }
    
    func load(taskId: UUID) async {
        isLoading = true
        // TODO: integrate API; placeholder demo data
        await Task.sleep(200_000_000)
        participants = participants
        invites = invites
        isLoading = false
    }
    
    func changeRole(_ participant: TaskParticipant, to role: TaskParticipant.Role) async {
        // TODO: integrate API
    }
    
    func remove(_ participant: TaskParticipant) async {
        // TODO: integrate API
    }
    
    func resend(_ invite: TaskInvite) async {
        // TODO: integrate API
    }
    
    func copyLink(_ invite: TaskInvite) {
        UIPasteboard.general.string = invite.link
    }
    
    func revoke(_ invite: TaskInvite) async {
        // TODO: integrate API
    }
}

struct TaskParticipant: Identifiable, Hashable {
    enum Role: String, CaseIterable { case owner, editor, viewer
        var displayName: String {
            switch self { case .owner: return "Owner"; case .editor: return "Editor"; case .viewer: return "Viewer" }
        }
    }
    let id: UUID
    let displayName: String
    let email: String?
    var role: Role
}

struct TaskInvite: Identifiable, Hashable {
    let id: UUID
    let targetDisplay: String
    let link: String
    let statusDisplay: String
}


