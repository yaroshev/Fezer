import SwiftUI

// MARK: - Task Archive View
/// Displays completed tasks grouped by completion date. Accessed via History in TasksView menu.
struct TaskArchiveView: View {
    @ObservedObject var viewModel: TasksScreenViewModel
    var onTaskUpdate: () -> Void
    var isShared: (TaskDetailed) -> Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var selectedTask: TaskDetailed?

    private var completedTasks: [TaskDetailed] {
        let base = viewModel.tasks.filter { $0.status == .completed }
        let term = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !term.isEmpty else { return base.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) } }
        return base.filter {
            let haystack = [
                $0.title,
                $0.description ?? "",
                $0.projectName ?? "",
                $0.assignedFullName ?? ""
            ].joined(separator: " ").lowercased()
            return haystack.contains(term)
        }.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    private var dateGroups: [(key: String, tasks: [TaskDetailed])] {
        let cal = Calendar.current
        let now = Date()

        func sectionKey(for date: Date) -> String {
            if cal.isDateInToday(date) { return "Today" }
            if cal.isDateInYesterday(date) { return "Yesterday" }
            if let weekStart = cal.date(byAdding: .day, value: -7, to: now),
               date >= weekStart { return "This Week" }
            if let monthStart = cal.date(byAdding: .day, value: -30, to: now),
               date >= monthStart { return "This Month" }
            return "Older"
        }

        let grouped = Dictionary(grouping: completedTasks) { task -> String in
            sectionKey(for: task.completedAt ?? task.updatedAt ?? task.createdAt)
        }

        let order = ["Today", "Yesterday", "This Week", "This Month", "Older"]
        return order.compactMap { key in
            guard let tasks = grouped[key], !tasks.isEmpty else { return nil }
            return (key: key, tasks: tasks.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) })
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if completedTasks.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(dateGroups, id: \.key) { group in
                        Section {
                            ForEach(group.tasks) { task in
                                archiveRow(for: task)
                            }
                        } header: {
                            archiveSectionHeader(key: group.key, count: group.tasks.count)
                        }
                        .listRowInsets(EdgeInsets(top: 5, leading: 8, bottom: 5, trailing: 8))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color(.systemGroupedBackground))
                    }
                }
                .listStyle(.plain)
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .contentMargins(.bottom, 24)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color(.systemGroupedBackground))
        .background(
            NavigationLink(
                destination: Group {
                    if let task = selectedTask { TaskDetailSheet(task: task, onTaskUpdate: onTaskUpdate) }
                },
                isActive: Binding(
                    get: { selectedTask != nil },
                    set: { if !$0 { selectedTask = nil } }
                )
            ) { EmptyView() }
            .hidden()
        )
        .navigationTitle("Archive")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search completed tasks…")
        .refreshable { await viewModel.load(force: true) }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green.opacity(0.7))
            Text("No completed tasks yet")
                .font(.title3.weight(.semibold))
            Text("Tasks you complete will appear here")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 80)
    }

    private func archiveSectionHeader(key: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: sectionIcon(for: key))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(key)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(count)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private func sectionIcon(for key: String) -> String {
        switch key {
        case "Today": return "sun.max.fill"
        case "Yesterday": return "moon.fill"
        case "This Week": return "calendar"
        case "This Month": return "calendar.badge.clock"
        default: return "archivebox.fill"
        }
    }

    @ViewBuilder
    private func archiveRow(for task: TaskDetailed) -> some View {
        Button { selectedTask = task } label: {
            TaskRowView(
                task: task,
                user: AuthManager.shared.currentUser!,
                onTaskTap: {},
                onTaskUpdate: onTaskUpdate,
                isTappable: false,
                isSharedWithMe: isShared(task)
            )
        }
        .buttonStyle(.plain)
    }
}
