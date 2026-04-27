import SwiftUI

struct AssignChecklistItemSheet: View {
    let task: TaskDetailed
    let item: Obj
    @ObservedObject var viewModel: TaskDetailViewModel
    var onDismiss: () -> Void
    
    @StateObject private var participantsVM = TaskParticipantsViewModel()
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "checklist")
                            .font(.system(size: 20))
                            .foregroundColor(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.itemText ?? item.name)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(2)
                            if let assignedId = item.assignedTo {
                                Text("Assigned to \(viewModel.getUserName(assignedId))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Checklist Item")
                }
                
                Section {
                    Button {
                        Task { await viewModel.assignChecklistItem(item, to: nil) }
                        onDismiss()
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "person.slash")
                                .foregroundColor(.secondary)
                            Text("Unassigned")
                                .foregroundColor(item.assignedTo == nil ? .accentColor : .primary)
                            if item.assignedTo == nil {
                                Spacer()
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.accentColor)
                            }
                        }
                    }
                    
                    if participantsVM.isLoading {
                        HStack {
                            ProgressView()
                            Text("Loading participants…")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    } else {
                        ForEach(participantsVM.participants.filter { $0.userId != nil }) { participant in
                            let userId = participant.userId!
                            Button {
                                Task { await viewModel.assignChecklistItem(item, to: userId) }
                                onDismiss()
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImageView(
                                        url: participant.avatarUrl,
                                        size: 36,
                                        cornerRadius: 18,
                                        initials: AvatarInitials.fromDisplayName(participant.displayName),
                                        initialsTextColor: .blue,
                                        initialsFill: AnyShapeStyle(Color.blue.opacity(0.15))
                                    )
                                    Text(participant.displayName)
                                        .foregroundColor(.primary)
                                    if item.assignedTo == userId {
                                        Spacer()
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    Text("Assign to")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Assign Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        onDismiss()
                        dismiss()
                    }
                }
            }
            .task { await participantsVM.load(taskId: task.id) }
        }
    }
}
