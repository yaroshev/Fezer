import SwiftUI

// MARK: - Time Range

private enum HistoryTimeRange: String, CaseIterable {
    case today = "Today"
    case week = "7 Days"
    case month = "30 Days"
    case all = "All"

    func includes(_ date: Date) -> Bool {
        let cal = Calendar.current
        let now = Date()
        switch self {
        case .today: return cal.isDate(date, inSameDayAs: now)
        case .week: return date >= cal.date(byAdding: .day, value: -7, to: now) ?? now
        case .month: return date >= cal.date(byAdding: .day, value: -30, to: now) ?? now
        case .all: return true
        }
    }
}

// MARK: - Tool History View

struct ToolHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var toolLogs: [ToolLog] = []
    @State private var toolCache: [UUID: Tool] = [:]
    @State private var userCache: [UUID: User] = [:]
    @State private var profileUserDestination: User?
    @State private var isLoading = false
    @State private var errorMessage: String?

    @State private var timeRange: HistoryTimeRange = .month
    @State private var selectedActions: Set<ToolAction> = []
    @State private var showInspectionHistory = false

    let toolId: UUID?
    let userId: UUID?

    init(forTool toolId: UUID) {
        self.toolId = toolId
        self.userId = nil
    }

    init(forUser userId: UUID) {
        self.toolId = nil
        self.userId = userId
    }

    private var filteredLogs: [ToolLog] {
        var result = toolLogs
        result = result.filter { timeRange.includes($0.timestamp) }
        if !selectedActions.isEmpty {
            result = result.filter { selectedActions.contains($0.toolAction) }
        }
        return result
    }

    private var groupedLogs: [(date: String, logs: [ToolLog])] {
        Dictionary(grouping: filteredLogs) { Formatters.dateMedium.string(from: $0.timestamp) }
            .map { (date: $0.key, logs: $0.value.sorted { $0.timestamp > $1.timestamp }) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading history…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if toolLogs.isEmpty {
                    emptyState
                } else if filteredLogs.isEmpty {
                    filteredEmptyState
                } else {
                    historyContent
                }
            }
            .navigationTitle("Tool History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if toolId != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showInspectionHistory = true
                        } label: {
                            Label("Inspections", systemImage: "clipboard")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showInspectionHistory) {
                if let id = toolId {
                    ToolInspectionHistoryView(toolId: id, toolName: toolCache[id]?.name, onDismiss: { showInspectionHistory = false })
                }
            }
            .navigationDestination(item: $profileUserDestination) { user in
                ProfileView(user: user)
            }
            .task { await loadHistory() }
            .refreshable { await loadHistory() }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
    }

    // MARK: - Empty States

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No History", systemImage: "clock.arrow.circlepath")
                .font(.title2)
        } description: {
            Text("Tool activity will appear here.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filteredEmptyState: some View {
        ContentUnavailableView {
            Label("No Matches", systemImage: "line.3.horizontal.decrease.circle")
                .font(.title2)
        } description: {
            Text("No history matches your filters. Try adjusting them.")
        } actions: {
            Button("Clear Filters") {
                withAnimation(.snappy) {
                    timeRange = .all
                    selectedActions = []
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Content

    private var historyContent: some View {
        List {
            filterSection
            historySections
        }
        .listStyle(.insetGrouped)
    }

    private var filterSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                timeRangeRow
                actionFilterRow
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            .listRowBackground(Color.clear)
        }
    }

    private var timeRangeRow: some View {
        HStack(spacing: 8) {
            ForEach(HistoryTimeRange.allCases, id: \.self) { range in
                Button {
                    withAnimation(.snappy) { timeRange = range }
                } label: {
                    Text(range.rawValue)
                        .font(.subheadline)
                        .fontWeight(timeRange == range ? .semibold : .regular)
                        .foregroundStyle(timeRange == range ? .white : .secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(timeRange == range ? Color.accentColor : Color(.tertiarySystemFill))
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    private var actionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                actionChip("All", isSelected: selectedActions.isEmpty) {
                    withAnimation(.snappy) { selectedActions = [] }
                }
                ForEach(ToolAction.allCases, id: \.self) { action in
                    actionChip(action.displayName, isSelected: selectedActions.contains(action)) {
                        withAnimation(.snappy) {
                            if selectedActions.contains(action) {
                                selectedActions.remove(action)
                            } else {
                                selectedActions.insert(action)
                            }
                        }
                    }
                }
            }
        }
    }

    private func actionChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? .white : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.accentColor : Color(.tertiarySystemFill))
                )
        }
        .buttonStyle(.plain)
    }

    private var historySections: some View {
        let showToolNames = userId != nil
        return ForEach(groupedLogs, id: \.date) { group in
            Section {
                ForEach(group.logs) { log in
                    ToolHistoryRow(
                        log: log,
                        toolName: showToolNames ? toolCache[log.toolId]?.name : nil,
                        user: userCache[log.userId],
                        onUserTap: { userId in
                            if let u = userCache[userId] {
                                profileUserDestination = u
                            } else {
                                Task {
                                    if let u = try? await ProfileService.shared.fetchUserProfile(userId: userId) {
                                        await MainActor.run {
                                            userCache[userId] = u
                                            profileUserDestination = u
                                        }
                                    }
                                }
                            }
                        }
                    )
                }
            } header: {
                HStack {
                    Text(group.date)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(group.logs.count)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    // MARK: - Data

    private func loadHistory() async {
        isLoading = true
        errorMessage = nil

        do {
            let service = ToolService.shared
            if let toolId {
                toolLogs = try await service.fetchLogs(forTool: toolId)
            } else if let userId {
                toolLogs = try await service.fetchLogs(for: userId)
            }

            let uniqueToolIds = Set(toolLogs.map(\.toolId))
            let missingIds = uniqueToolIds.subtracting(toolCache.keys)
            for id in missingIds {
                if let tool = try? await service.fetch(byId: id) {
                    toolCache[id] = tool
                }
            }

            let uniqueUserIds = Set(toolLogs.map(\.userId))
            let missingUserIds = uniqueUserIds.subtracting(userCache.keys)
            for id in missingUserIds {
                if let user = try? await ProfileService.shared.fetchUserProfile(userId: id) {
                    userCache[id] = user
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

// MARK: - History Row

struct ToolHistoryRow: View {
    let log: ToolLog
    let toolName: String?
    var user: User?
    var onUserTap: ((UUID) -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Button {
                onUserTap?(log.userId)
            } label: {
                if let user {
                    AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                } else {
                    Circle()
                        .fill(Color(.tertiarySystemFill))
                        .frame(width: 36, height: 36)
                        .overlay(ProgressView().controlSize(.small))
                }
            }
            .buttonStyle(.plain)
            .disabled(onUserTap == nil)

            Image(systemName: log.toolAction.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(actionColor)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(actionColor.opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(log.toolAction.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)

                HStack(spacing: 4) {
                    if let user {
                        Text(user.displayName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.quaternary)
                    }
                    Text(Formatters.timeShort.string(from: log.timestamp))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let name = toolName {
                        Text("·")
                            .foregroundStyle(.quaternary)
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if hasMeaningfulLocation {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin")
                            .font(.caption2)
                        Text(log.locationDisplay)
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }

                if let notes = log.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .italic()
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)
        }
        .padding(.vertical, 4)
    }

    private var hasMeaningfulLocation: Bool {
        !log.locationDisplay.isEmpty && log.locationDisplay != "Unknown Location"
    }

    private var actionColor: Color {
        switch log.toolAction {
        case .checkOut: return .orange
        case .checkIn, .found: return .green
        case .transfer, .created, .locationRecorded: return .blue
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1)
        case .lost: return .red
        case .updated: return .gray
        }
    }
}
