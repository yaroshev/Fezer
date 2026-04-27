import SwiftUI

struct ProjectTeamsSheet: View {
    let project: Project
    @StateObject private var viewModel: ProjectTeamsOverviewViewModel
    @State private var selectedMode: ProjectTeamsSheetMode = .all

    init(project: Project) {
        self.project = project
        _viewModel = StateObject(wrappedValue: ProjectTeamsOverviewViewModel(project: project))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                modeSwitcher
                Text(selectedMode.explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color(.secondarySystemGroupedBackground))
                Divider()
                if viewModel.isLoading { loadingView } else { content }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.loadTeamsData() }
            .refreshable { await viewModel.refreshTeamsData() }
        }
    }

    private var navigationTitle: String {
        let n = viewModel.count(for: selectedMode)
        return "\(selectedMode.rawValue) · \(n)"
    }

    private var modeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(ProjectTeamsSheetMode.allCases, id: \.self) { mode in
                Button(action: { withAnimation { selectedMode = mode } }) {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: mode.icon).font(.system(size: 14, weight: .medium))
                            Text(mode.rawValue).font(.system(size: 15, weight: .medium))
                            Text("(\(viewModel.count(for: mode)))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(selectedMode == mode ? Color.accentColor : .secondary)
                        Rectangle()
                            .fill(selectedMode == mode ? Color.accentColor : Color.clear)
                            .frame(height: 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 12)
        .background(Color(.systemGroupedBackground))
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.2).tint(.accentColor)
            Text("Loading people…").font(.headline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        Group {
            if viewModel.peoplePresentations.isEmpty {
                emptyStateView
            } else {
                let list = viewModel.presentations(for: selectedMode)
                if list.isEmpty {
                    emptyFilterStateView
                } else {
                    peopleScrollView(list)
                }
            }
        }
    }

    private func peopleScrollView(_ list: [ProjectPersonPresentation]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(list) { row in
                    personCard(row)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
    }

    private func personCard(_ row: ProjectPersonPresentation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.displayName)
                        .font(.headline)
                    Text("\(row.openTaskCount) open task\(row.openTaskCount == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            switch selectedMode {
            case .all:
                allModeDetail(row)
            case .scheduled:
                scheduledModeDetail(row)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func allModeDetail(_ row: ProjectPersonPresentation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if row.tasks.isEmpty {
                Text("No tasks assigned on this project.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                Text("Latest assignments")
                    .font(.subheadline.weight(.semibold))
                ForEach(row.tasks.prefix(4)) { t in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.blue.opacity(0.35))
                            .frame(width: 6, height: 6)
                        Text(t.title)
                            .font(.subheadline)
                        Spacer()
                    }
                }
                if row.tasks.count > 4 {
                    Text("\(row.tasks.count - 4) more")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private func scheduledModeDetail(_ row: ProjectPersonPresentation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if row.scheduledTasks.isEmpty {
                Text("No dated open tasks for them on this project.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(row.scheduledTasks) { t in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.title)
                            .font(.subheadline.weight(.medium))
                        Text(expectedWindow(start: t.startDate, due: t.dueDate))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func expectedWindow(start: Date?, due: Date?) -> String {
        let df = Date.FormatStyle(date: .abbreviated, time: .shortened)
        switch (start, due) {
        case let (s?, d?):
            return "Window: \(s.formatted(df)) → \(d.formatted(df))"
        case let (s?, nil):
            return "Starts: \(s.formatted(df))"
        case let (nil, d?):
            return "Due: \(d.formatted(df))"
        default:
            return "No start or due date"
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.2").font(.system(size: 48)).foregroundStyle(.blue.opacity(0.6))
            Text("No assignees yet")
                .font(.title3)
                .fontWeight(.semibold)
            Text("When tasks on this project have someone in the assignee field, they show up here with scheduled status.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var emptyFilterStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(emptyFilterTitle)
                .font(.headline)
            Text(emptyFilterSubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var emptyFilterTitle: String {
        switch selectedMode {
        case .all: return "Nothing to show"
        case .scheduled: return "Nothing scheduled"
        }
    }

    private var emptyFilterSubtitle: String {
        switch selectedMode {
        case .all:
            return "Try pulling to refresh."
        case .scheduled:
            return "Set start or due dates on assigned tasks to see planned work."
        }
    }
}
