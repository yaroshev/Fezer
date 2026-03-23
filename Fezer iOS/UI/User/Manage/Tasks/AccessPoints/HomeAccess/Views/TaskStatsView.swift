import SwiftUI

struct TaskStatsView: View {
    @ObservedObject var viewModel: TasksScreenViewModel
    @ObservedObject var filterState: TaskFilterState

    @Environment(\.dismiss) private var dismiss

    private let organizer = TaskOrganizer.shared

    private var allTasks: [TaskDetailed] { viewModel.filtered(with: filterState) }
    private var stats: TaskStats { organizer.stats(from: allTasks) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                overviewCards
                statusBreakdown
                priorityBreakdown
                projectBreakdown
                assigneeBreakdown
                hoursCard
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Task Statistics")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") { dismiss() }.fontWeight(.semibold)
            }
        }
    }

    // MARK: - Overview

    private var overviewCards: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            statCard(value: "\(stats.total)", label: "Total", color: .primary)
            statCard(value: "\(stats.overdue)", label: "Overdue", color: .red)
            statCard(value: "\(stats.urgent)", label: "Urgent", color: .orange)
            statCard(value: "\(stats.active)", label: "Active", color: .blue)
            statCard(value: "\(stats.upcoming)", label: "Upcoming", color: .purple)
            statCard(value: completionPercent, label: "Completion", color: .green)
        }
    }

    private var completionPercent: String {
        let pct = stats.completionRate * 100
        return String(format: "%.0f%%", pct)
    }

    private func statCard(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(color)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Status Breakdown

    private var statusBreakdown: some View {
        breakdownSection(
            title: "By Status",
            icon: "circle.inset.filled",
            groups: organizer.groupStats(from: allTasks, by: .status),
            colorForName: statusColorForName
        )
    }

    // MARK: - Priority Breakdown

    private var priorityBreakdown: some View {
        breakdownSection(
            title: "By Priority",
            icon: "flag.fill",
            groups: organizer.groupStats(from: allTasks, by: .priority),
            colorForName: priorityColorForName
        )
    }

    // MARK: - Project Breakdown

    private var projectBreakdown: some View {
        breakdownSection(
            title: "By Project",
            icon: "building.2",
            groups: organizer.groupStats(from: allTasks, by: .project),
            colorForName: { _ in .blue }
        )
    }

    // MARK: - Assignee Breakdown

    private var assigneeBreakdown: some View {
        breakdownSection(
            title: "By Assignee",
            icon: "person.fill",
            groups: organizer.groupStats(from: allTasks, by: .assignee),
            colorForName: { _ in .accentColor }
        )
    }

    // MARK: - Hours

    @ViewBuilder
    private var hoursCard: some View {
        if stats.estimatedHours > 0 || stats.actualHours > 0 {
            VStack(alignment: .leading, spacing: 12) {
                Label("Hours", systemImage: "clock")
                    .font(.headline)

                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(format: "%.1f", stats.estimatedHours))
                            .font(.title3.weight(.bold))
                        Text("Estimated").font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(format: "%.1f", stats.actualHours))
                            .font(.title3.weight(.bold))
                        Text("Actual").font(.caption).foregroundStyle(.secondary)
                    }
                    if stats.estimatedHours > 0 {
                        VStack(alignment: .leading, spacing: 4) {
                            let ratio = stats.actualHours / stats.estimatedHours * 100
                            Text(String(format: "%.0f%%", ratio))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(ratio > 100 ? .red : .green)
                            Text("Utilization").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
    }

    // MARK: - Breakdown Helper

    private func breakdownSection(
        title: String,
        icon: String,
        groups: [TaskStats.GroupStat],
        colorForName: @escaping (String) -> Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.headline)

            if groups.isEmpty {
                Text("No data").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(groups) { group in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(colorForName(group.name))
                            .frame(width: 4, height: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.name)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            if group.overdue > 0 {
                                Text("\(group.overdue) overdue")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                        }

                        Spacer()

                        Text("\(group.count)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)

                        GeometryReader { geo in
                            Capsule()
                                .fill(colorForName(group.name).opacity(0.25))
                                .frame(width: geo.size.width)
                                .overlay(alignment: .leading) {
                                    Capsule()
                                        .fill(colorForName(group.name))
                                        .frame(width: geo.size.width * group.percentage)
                                }
                        }
                        .frame(width: 60, height: 6)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Color Mappings

    private func statusColorForName(_ name: String) -> Color {
        switch name {
        case "Active": return .blue
        case "Upcoming": return .orange
        case "Completed": return .green
        case "On Hold": return .yellow
        case "Cancelled": return .red
        default: return .gray
        }
    }

    private func priorityColorForName(_ name: String) -> Color {
        switch name {
        case "Urgent": return .red
        case "High": return .orange
        case "Medium": return .blue
        case "Low": return .green
        default: return .gray
        }
    }
}
