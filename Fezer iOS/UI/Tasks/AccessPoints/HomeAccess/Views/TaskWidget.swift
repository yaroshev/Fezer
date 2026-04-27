import SwiftUI

struct TaskWidget: View {
    @StateObject private var viewModel = TaskWidgetViewModel()
    let onTaskWidgetTap: () -> Void

    var body: some View {
        Button(action: {
            onTaskWidgetTap()
            Task { await viewModel.markAllTaskNotificationsAsRead() }
        }) {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, 10)

                if viewModel.isLoading {
                    loadingState
                } else if let next = viewModel.nextTask {
                    nextTaskCard(next)
                } else {
                    emptyState
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .onAppear { Task { await viewModel.loadTaskData() } }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Text("NOW")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .kerning(1)

            Spacer()

            if viewModel.hasUnreadTasks && viewModel.hasActiveTasks {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
            }

            if viewModel.hasActiveTasks {
                Text("\(viewModel.taskCount)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Next Task

    private func nextTaskCard(_ task: TaskDetailed) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(task.priorityDotColor)
                    .frame(width: 8, height: 8)
                    .padding(.top, 5)

                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 6) {
                        if let spatial = task.spatialLabel {
                            HStack(spacing: 3) {
                                Image(systemName: "mappin")
                                    .font(.system(size: 10, weight: .semibold))
                                Text(spatial)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.secondary)
                        }

                        if task.spatialLabel != nil && task.temporalLabel != nil {
                            Text("·")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.quaternary)
                        }

                        if let temporal = task.temporalLabel {
                            Text(temporal)
                                .foregroundStyle(task.temporalColor)
                        }

                        Spacer(minLength: 0)
                    }
                    .font(.system(size: 12))
                }
            }

            if task.pathProgress > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(.quaternarySystemFill))
                        Capsule()
                            .fill(task.pathProgress >= 0.7 ? Color.green : (task.pathProgress >= 0.3 ? Color.orange : Color.blue))
                            .frame(width: geo.size.width * task.pathProgress)
                    }
                }
                .frame(height: 3)
            }

            if viewModel.remainingCount > 0 {
                Text("+ \(viewModel.remainingCount) more")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - States

    private var loadingState: some View {
        HStack(spacing: 8) {
            ProgressView().scaleEffect(0.8).tint(.secondary)
            Text("Loading…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 4) {
            Text("All clear")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.secondary)
            Text("No active tasks right now")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 12)
    }
}

#Preview {
    TaskWidget(onTaskWidgetTap: {})
        .padding()
}
