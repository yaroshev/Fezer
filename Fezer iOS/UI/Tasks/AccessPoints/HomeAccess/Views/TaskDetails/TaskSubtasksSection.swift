import SwiftUI

struct TaskSubtasksSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    let onNavigate: (Obj) -> Void

    @State private var newSubtaskTitle = ""
    @State private var isCreatingSubtask = false

    private var progress: (completed: Int, total: Int) {
        viewModel.childTaskProgress
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if viewModel.isLoadingChildTasks && viewModel.childTasks.isEmpty {
                loadingState
            }

            if !viewModel.childTasks.isEmpty {
                HStack(spacing: 8) {
                    Text("SUB-TASKS")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .kerning(0.5)
                    Spacer()
                    Text("\(progress.completed)/\(progress.total)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(progress.completed == progress.total ? .green : .secondary)
                }

                progressBar

                VStack(spacing: 4) {
                    ForEach(viewModel.childTasks) { child in
                        subtaskRow(child)
                    }
                }
            }

            addSubtaskField
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var loadingState: some View {
        HStack(spacing: 8) {
            ProgressView().scaleEffect(0.8)
            Text("Loading sub-tasks…")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemGroupedBackground))
                    .frame(height: 6)
                Capsule()
                    .fill(progress.completed == progress.total ? Color.green : Color.blue)
                    .frame(width: progress.total > 0 ? geo.size.width * CGFloat(progress.completed) / CGFloat(progress.total) : 0, height: 6)
                    .animation(.easeInOut(duration: 0.3), value: progress.completed)
            }
        }
        .frame(height: 6)
    }

    private func subtaskRow(_ child: Obj) -> some View {
        let grandchildCount = viewModel.childTaskCounts[child.id] ?? 0
        return Button { onNavigate(child) } label: {
            HStack(spacing: 10) {
                Image(systemName: child.taskStatus == .completed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(child.taskStatus == .completed ? .green : Color(.tertiaryLabel))

                VStack(alignment: .leading, spacing: 2) {
                    Text(child.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(child.taskStatus == .completed ? .secondary : .primary)
                        .strikethrough(child.taskStatus == .completed)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if let loc = child.spatialLabel, !loc.isEmpty {
                            Text(loc)
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        if grandchildCount > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "list.bullet.indent")
                                    .font(.system(size: 9, weight: .semibold))
                                Text("\(grandchildCount)")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                priorityDot(child.taskPriority)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.quaternary)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Add Sub-task

    private var addSubtaskField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle")
                .font(.system(size: 16))
                .foregroundStyle(Color(.tertiaryLabel))

            TextField("Add sub-task…", text: $newSubtaskTitle)
                .font(.system(size: 14))
                .textFieldStyle(.plain)
                .submitLabel(.done)
                .onSubmit { createSubtask() }
                .disabled(isCreatingSubtask)

            if isCreatingSubtask {
                ProgressView().scaleEffect(0.7)
            } else if !newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(action: createSubtask) {
                    Image(systemName: "arrow.up.circle.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 20))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemGroupedBackground))
        .cornerRadius(8)
    }

    private func createSubtask() {
        let title = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !isCreatingSubtask else { return }
        isCreatingSubtask = true
        Task {
            _ = await viewModel.createChildTask(title: title, for: task)
            newSubtaskTitle = ""
            isCreatingSubtask = false
        }
    }

    // MARK: - Helpers

    private func priorityDot(_ priority: FezerTaskPriority) -> some View {
        Circle()
            .fill(dotColor(priority))
            .frame(width: 8, height: 8)
    }

    private func dotColor(_ priority: FezerTaskPriority) -> Color {
        switch priority {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }
}
