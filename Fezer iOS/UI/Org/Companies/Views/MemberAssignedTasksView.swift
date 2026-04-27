import SwiftUI

/// Full list of tasks assigned to a member (`meta.assigned_to` in org).
struct MemberAssignedTasksView: View {
    let userId: UUID
    let orgId: UUID
    let displayName: String

    @State private var tasks: [TaskDetailed] = []
    @State private var isLoading = true
    @State private var selectedTask: TaskDetailed?
    @State private var error: String?

    var body: some View {
        Group {
            if isLoading && tasks.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if tasks.isEmpty {
                OrgEmptyState(
                    icon: "checkmark.circle",
                    title: "No assigned tasks",
                    message: "Nothing is currently assigned to \(displayName) in this organization."
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(tasks) { task in
                        Button {
                            selectedTask = task
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(statusColor(for: task.status))
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 4) {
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
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Tasks for \(displayName)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
            Task { await load() }
        }
        .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            if let error { Text(error) }
        }
        .navigationDestination(item: $selectedTask) { task in
            TaskDetailSheet(task: task, showsModalDismissButton: false)
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let objs = try await Store.shared.tasksAssignedToUser(
                userId: userId,
                orgId: orgId,
                includeCompleted: true,
                limit: 500
            )
            tasks = objs.map { $0.asTaskDetailed() }
        } catch {
            tasks = []
            self.error = error.localizedDescription
        }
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
}
