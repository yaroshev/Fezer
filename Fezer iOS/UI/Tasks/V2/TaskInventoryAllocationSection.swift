import SwiftUI

// MARK: - Task detail: tools & supplies (V2)
/// Links inventory via `allocated_to_task` through `Store` only.

struct TaskInventoryAllocationSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel

    @State private var showAddPicker = false
    @State private var removalConfirm: TaskInventoryAllocationRow?
    @State private var scopedProjectTitle: String?

    private var canEdit: Bool { viewModel.canEditTask(task) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("TOOLS & SUPPLIES")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                Spacer()
                if canEdit {
                    Button {
                        showAddPicker = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.blue)
                            .font(.system(size: 22, weight: .semibold))
                            .accessibilityLabel("Add tool or supply")
                    }
                }
            }

            if let title = scopedProjectTitle {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "building.2.fill")
                        .font(.caption)
                        .foregroundStyle(.blue)
                    Text("Only items tagged to \(title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }

            if let hint = TaskResourceLocationReconciler.compactHint(for: task) {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if viewModel.isLoadingTaskInventory && viewModel.taskInventoryRows.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Loading…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
            } else if viewModel.taskInventoryRows.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "cube.transparent")
                        .foregroundStyle(.secondary)
                    Text("None linked")
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                    Spacer()
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(viewModel.taskInventoryRows) { row in
                        allocationRow(row)
                        if row.id != viewModel.taskInventoryRows.last?.id {
                            Divider()
                                .padding(.leading, 56)
                        }
                    }
                }
            }
        }
        .task(id: task.id) {
            await refreshScopeTitle()
        }
        .sheet(isPresented: $showAddPicker) {
            TaskAddInventoryPickerSheet(
                task: task,
                excludedObjectIds: Set(viewModel.taskInventoryRows.map(\.object.id)),
                onPick: { obj in
                    showAddPicker = false
                    Task { await viewModel.addTaskInventoryObject(obj, to: task) }
                },
                onPickMany: { objs in
                    showAddPicker = false
                    Task { await viewModel.addTaskInventoryObjects(objs, to: task) }
                },
                onCancel: { showAddPicker = false }
            )
        }
        .confirmationDialog(
            "Remove from task?",
            isPresented: Binding(
                get: { removalConfirm != nil },
                set: { if !$0 { removalConfirm = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let row = removalConfirm {
                    Task { await viewModel.removeTaskInventoryAllocation(row, task: task) }
                }
                removalConfirm = nil
            }
            Button("Cancel", role: .cancel) { removalConfirm = nil }
        } message: {
            Text("The item stays in inventory; only this task link is removed.")
        }
    }

    private func refreshScopeTitle() async {
        guard let pid = await TaskInventoryScope.resolvedProjectId(for: task) else {
            scopedProjectTitle = nil
            return
        }
        scopedProjectTitle = await TaskInventoryScope.resolvedProjectTitle(for: task, projectId: pid)
    }

    private func allocationRow(_ row: TaskInventoryAllocationRow) -> some View {
        HStack(alignment: .center, spacing: 12) {
            InventoryObjectAvatarView(object: row.object, size: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(row.object.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(TaskResourceLocationReconciler.primaryLocationLine(last: row.lastLocation))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if canEdit {
                Button {
                    removalConfirm = row
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove from task")
            }
        }
        .padding(.vertical, 6)
    }
}
