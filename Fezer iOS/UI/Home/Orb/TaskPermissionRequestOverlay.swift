import SwiftUI

/// Full-screen card overlay (same visual language as `WorkspacePickerOverlay` / `profileCardStyle`).
struct TaskPermissionRequestOverlay: View {
    @Binding var isPresented: Bool
    let taskTitle: String
    /// Permission kinds the participant may still ask for (typically excludes kinds already granted or already requested this session).
    let availableKinds: [Store.TaskPermissionRequestKind]
    var isSending: Bool
    var onSend: ([Store.TaskPermissionRequestKind]) -> Void

    @State private var selected: Set<Store.TaskPermissionRequestKind> = []

    var body: some View {
        GeometryReader { geo in
            let edgeInset: CGFloat = 20
            let cardMaxWidth = min(400, geo.size.width - edgeInset * 2)
            let safeHeight = geo.size.height - geo.safeAreaInsets.top - geo.safeAreaInsets.bottom
            let cardMaxHeight = min(safeHeight - edgeInset * 2, 520)

            ZStack(alignment: .center) {
                Rectangle()
                    .fill(.thinMaterial)
                    .overlay { Color.black.opacity(0.18) }
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.2)) { isPresented = false }
                    }
                    .accessibilityLabel("Dismiss")

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Request permissions")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 6)

                        Text(taskTitle)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)

                        Text("Choose what to ask the task creator to allow. They’ll get a notification.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)

                        Divider()

                        ForEach(Array(availableKinds.enumerated()), id: \.element.rawValue) { index, kind in
                            Toggle(isOn: binding(for: kind)) {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(kind.title)
                                        Text(kind.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: kind.symbol)
                                }
                            }
                            .tint(.accentColor)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 16)
                            if index < availableKinds.count - 1 {
                                Divider()
                                    .padding(.leading, 16)
                            }
                        }

                        Divider()

                        HStack(spacing: 12) {
                            Button {
                                withAnimation(.easeOut(duration: 0.2)) { isPresented = false }
                            } label: {
                                Text("Cancel")
                                    .font(.body.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                let kinds = availableKinds.filter { selected.contains($0) }
                                guard !kinds.isEmpty else { return }
                                onSend(kinds)
                            } label: {
                                HStack(spacing: 8) {
                                    if isSending {
                                        ProgressView()
                                            .scaleEffect(0.9)
                                    }
                                    Text("Send")
                                        .font(.body.weight(.semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(selected.isEmpty || isSending)
                        }
                        .padding(16)
                    }
                    .profileCardStyle()
                    .frame(maxWidth: cardMaxWidth, alignment: .leading)
                }
                .frame(maxWidth: cardMaxWidth, maxHeight: cardMaxHeight, alignment: .center)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .center)))
        .onAppear {
            selected = Set(availableKinds)
        }
    }

    private func binding(for kind: Store.TaskPermissionRequestKind) -> Binding<Bool> {
        Binding(
            get: { selected.contains(kind) },
            set: { newValue in
                if newValue {
                    selected.insert(kind)
                } else {
                    selected.remove(kind)
                }
            }
        )
    }
}

private extension Store.TaskPermissionRequestKind {
    var title: String {
        switch self {
        case .canEditTaskDetails: return "Edit task details"
        case .canLeaveTask: return "Leave the task"
        case .canInviteParticipants: return "Add people"
        }
    }

    var subtitle: String {
        switch self {
        case .canEditTaskDetails: return "Title, description, and fields"
        case .canLeaveTask: return "Unassign or step away when needed"
        case .canInviteParticipants: return "Invite others to this task"
        }
    }

    var symbol: String {
        switch self {
        case .canEditTaskDetails: return "pencil"
        case .canLeaveTask: return "arrow.right.circle"
        case .canInviteParticipants: return "person.badge.plus"
        }
    }
}
