import SwiftUI

struct TaskDelegateSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    var onDelegated: (() -> Void)? = nil

    @State private var selectedUserId: UUID? = nil
    @State private var noteText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "arrowshape.turn.up.right.circle.fill").foregroundColor(.purple)
                Text("Delegate")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
                if viewModel.isDelegating {
                    ProgressView().scaleEffect(0.8)
                }
            }

            if viewModel.collaborators.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No collaborators yet")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text("Invite teammates in Participants, then delegate with precision.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(viewModel.collaborators, id: \.id) { collab in
                                // Collaborator edges: subject = user, target = task (see `Store.taskCollaborators`)
                                let uid = collab.subjectId
                                Button(action: { selectedUserId = uid }) {
                                    HStack(spacing: 8) {
                                        AsyncImageView(
                                            url: viewModel.getUserAvatarUrl(uid),
                                            size: 34,
                                            cornerRadius: 17,
                                            initials: viewModel.getUserInitials(uid),
                                            initialsTextColor: .primary,
                                            initialsFill: AnyShapeStyle(Color(.secondarySystemBackground))
                                        )
                                        Text(viewModel.getUserName(uid))
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.primary)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(selectedUserId == uid ? Color.purple.opacity(0.12) : Color(.systemBackground))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(selectedUserId == uid ? Color.purple : Color(.separator), lineWidth: selectedUserId == uid ? 1.5 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    TextField("Add a note (optional)", text: $noteText)
                        .textFieldStyle(.roundedBorder)

                    Button(action: delegateAction) {
                        HStack {
                            Image(systemName: "paperplane.fill")
                            Text("Delegate Task")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedUserId == nil || viewModel.isDelegating)
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        .onAppear {
            if selectedUserId == nil { selectedUserId = task.assignedTo }
            Task { await viewModel.loadCollaborators(for: task) }
        }
        .onChange(of: viewModel.delegateSuccessMessage) { _, msg in
            guard msg != nil else { return }
            onDelegated?()
        }
    }

    private func delegateAction() {
        guard let uid = selectedUserId else { return }
        Task { await viewModel.delegateTask(task, to: uid, note: noteText) }
    }
}


