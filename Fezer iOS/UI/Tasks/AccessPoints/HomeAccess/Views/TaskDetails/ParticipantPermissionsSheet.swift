import SwiftUI

// MARK: - Participant Permissions Sheet

/// Shows all participants grouped by Owner, Assignee, Collaborators. Creator or assignee (with edit) can manage permissions.
struct ParticipantPermissionsSheet: View {
    let task: TaskDetailed
    let canManage: Bool
    @Binding var canEdit: Bool
    @Binding var canComplete: Bool
    @Binding var canLeave: Bool
    @Binding var canInvite: Bool
    var onSave: () -> Void
    var onDone: () async -> Void
    /// Persists collaborator edge (`id`, then flags).
    var onCollaboratorPermissionsSave: (UUID, Bool, Bool, Bool, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = TaskParticipantsViewModel()
    /// Local edits on top of server-backed `TaskParticipant` collaborator flags.
    @State private var collaboratorPermissionOverrides: [UUID: CollaboratorPerms] = [:]

    private struct CollaboratorPerms: Equatable {
        var canEdit: Bool
        var canComplete: Bool
        var canLeave: Bool
        var canInvite: Bool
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
        NavigationStack {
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
            .onChange(of: vm.participants) { _, participants in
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
            .onChange(of: canEdit) { _, _ in onSave() }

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
            .onChange(of: canComplete) { _, _ in onSave() }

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
            .onChange(of: canLeave) { _, _ in onSave() }

            Toggle(isOn: $canInvite) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can add people")
                        Text("Invite others to this task")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "person.badge.plus")
                }
            }
            .tint(.blue)
            .onChange(of: canInvite) { _, _ in onSave() }
        }
    }

    private func baselineCollaboratorPerms(for participant: TaskParticipant) -> CollaboratorPerms {
        CollaboratorPerms(
            canEdit: participant.collaboratorCanEdit ?? false,
            canComplete: participant.collaboratorCanComplete ?? true,
            canLeave: participant.collaboratorCanLeave ?? true,
            canInvite: participant.collaboratorCanInvite ?? false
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
                onCollaboratorPermissionsSave(rowId, p.canEdit, p.canComplete, p.canLeave, p.canInvite)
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

            Toggle(isOn: collabBinding(participant: participant, keyPath: \.canInvite)) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Can add people")
                        Text("Invite others to this task")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } icon: {
                    Image(systemName: "person.badge.plus")
                }
            }
            .tint(.blue)
        }
    }
}
