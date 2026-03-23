import SwiftUI

/// Mirrors the tools inventory filter sheet: simple list, group + status (+ task priority), Reset / Done.
struct TaskOrganizationFilterSheet: View {
    @ObservedObject var filterState: TaskFilterState
    @Environment(\.dismiss) private var dismiss

    private let organizer = TaskOrganizer.shared

    private static let statusOrder: [FezerTaskStatus] = [.active, .upcoming, .onHold, .completed, .cancelled]
    private static let priorityOrder: [FezerTaskPriority] = [.extreme, .urgent, .high, .medium, .low]

    var body: some View {
        NavigationStack {
            List {
                taskFilterGroupBySection
                taskFilterStatusSection
                taskFilterPrioritySection
            }
            .navigationTitle("Filter & Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") { filterState.clearFilters() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var taskFilterGroupBySection: some View {
        Section("Group By") {
            ForEach(TaskOrganizationMode.allCases, id: \.self) { mode in
                Button {
                    filterState.organizationMode = mode
                } label: {
                    HStack {
                        Label(mode.displayName, systemImage: mode.icon)
                            .font(.body)
                        Spacer()
                        if filterState.organizationMode == mode {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .foregroundStyle(.primary)
            }
        }
    }

    private var taskFilterStatusSection: some View {
        Section("Status") {
            ForEach(Self.statusOrder, id: \.self) { status in
                Button {
                    if filterState.selectedStatuses.contains(status) {
                        filterState.selectedStatuses.remove(status)
                    } else {
                        filterState.selectedStatuses.insert(status)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(organizer.statusColor(status))
                            .frame(width: 10, height: 10)
                        Text(status.displayName)
                            .font(.body)
                        Spacer()
                        if filterState.selectedStatuses.contains(status) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .foregroundStyle(.primary)
            }
        }
    }

    private var taskFilterPrioritySection: some View {
        Section("Priority") {
            ForEach(Self.priorityOrder, id: \.self) { priority in
                Button {
                    if filterState.selectedPriorities.contains(priority) {
                        filterState.selectedPriorities.remove(priority)
                    } else {
                        filterState.selectedPriorities.insert(priority)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(organizer.priorityColor(priority))
                            .frame(width: 10, height: 10)
                        Text(priority.displayName)
                            .font(.body)
                        Spacer()
                        if filterState.selectedPriorities.contains(priority) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .foregroundStyle(.primary)
            }
        }
    }
}
