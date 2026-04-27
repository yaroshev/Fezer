import SwiftUI
import UIKit

// MARK: - Task Detail Participants Section (expandable)
struct TaskDetailParticipantsSection: View {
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
        .task(id: viewModel.participantsRefreshTick) {
            await vm.load(taskId: task.id)
        }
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

struct ParticipantAvatarView: View {
    let participant: TaskParticipant
    var size: CGFloat = 44

    var body: some View {
        AsyncImageView(
            url: participant.avatarUrl,
            size: size,
            cornerRadius: size / 2,
            initials: AvatarInitials.fromDisplayName(participant.displayName),
            initialsTextColor: .blue,
            initialsFill: AnyShapeStyle(Color.blue.opacity(0.15))
        )
    }
}

struct TaskDetailParticipantCard: View {
    let participant: TaskParticipant
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ParticipantAvatarView(participant: participant, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(participant.displayName)
                            .font(.system(size: 15, weight: .semibold))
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
