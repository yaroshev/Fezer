import SwiftUI

// MARK: - Time Range (shared pattern with ToolHistoryView)

private enum SupplyHistoryTimeRange: String, CaseIterable {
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

// MARK: - Supply History View

// MARK: - Collapsed Log Group (reduces noise for repeated consume/restock)

private struct SupplyLogGroup: Identifiable {
    let id: UUID
    let logs: [SupplyLog]

    init(logs: [SupplyLog]) {
        self.logs = logs
        self.id = logs.first!.id
    }

    var displayLog: SupplyLog { logs.first! }
    var count: Int { logs.count }
    var isCollapsed: Bool { count > 1 }
    var earliestTimestamp: Date { logs.map(\.timestamp).min() ?? displayLog.timestamp }
    var latestTimestamp: Date { logs.map(\.timestamp).max() ?? displayLog.timestamp }

    func collapsedDescription(unit: String?) -> String {
        guard isCollapsed else { return displayLog.actionDescription }
        switch displayLog.supplyAction {
        case .consume:
            if let d = displayLog.quantityDelta, d < 0 {
                let absVal = abs(d)
                let u = unit.map { " \($0)" } ?? ""
                return "Used \(absVal)\(u) × \(count)"
            }
        case .restock:
            if let d = displayLog.quantityDelta, d > 0 {
                let u = unit.map { " \($0)" } ?? ""
                return "Restocked +\(d)\(u) × \(count)"
            }
        default: break
        }
        return displayLog.actionDescription
    }
}

// MARK: - Supply History View

struct SupplyHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var logs: [SupplyLog] = []
    @State private var userCache: [UUID: User] = [:]
    @State private var profileUserDestination: User?
    @State private var isLoading = false
    @State private var errorMessage: String?

    @State private var timeRange: SupplyHistoryTimeRange = .month
    @State private var selectedActions: Set<SupplyAction> = []

    let supplyId: UUID
    var unit: String? = nil

    private var filteredLogs: [SupplyLog] {
        var result = logs.filter { timeRange.includes($0.timestamp) }
        if !selectedActions.isEmpty {
            result = result.filter { selectedActions.contains($0.supplyAction) }
        }
        return result
    }

    private var groupedLogs: [(date: String, groups: [SupplyLogGroup])] {
        let byDate = Dictionary(grouping: filteredLogs) { Formatters.dateMedium.string(from: $0.timestamp) }
        return byDate.map { date, dateLogs in
            let sorted = dateLogs.sorted { $0.timestamp > $1.timestamp }
            let groups = collapseLogs(sorted)
            return (date: date, groups: groups)
        }.sorted { $0.date > $1.date }
    }

    /// Collapse consecutive consume/restock logs with same user and quantityDelta into groups.
    private func collapseLogs(_ logs: [SupplyLog]) -> [SupplyLogGroup] {
        var result: [SupplyLogGroup] = []
        var current: [SupplyLog] = []

        for log in logs {
            let canCollapse = (log.supplyAction == .consume || log.supplyAction == .restock) && log.quantityDelta != nil
            let matchesCurrent = current.last.map { last in
                last.userId == log.userId && last.supplyAction == log.supplyAction && last.quantityDelta == log.quantityDelta
            } ?? false

            if canCollapse && matchesCurrent {
                current.append(log)
            } else {
                if !current.isEmpty {
                    result.append(SupplyLogGroup(logs: current))
                    current = []
                }
                if canCollapse {
                    current = [log]
                } else {
                    result.append(SupplyLogGroup(logs: [log]))
                }
            }
        }
        if !current.isEmpty {
            result.append(SupplyLogGroup(logs: current))
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading history…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if logs.isEmpty {
                    emptyState
                } else if filteredLogs.isEmpty {
                    filteredEmptyState
                } else {
                    historyContent
                }
            }
            .navigationTitle("Supply History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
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
            Label("No History", systemImage: "clock.arrow.circlepath").font(.title2)
        } description: {
            Text("Supply activity will appear here.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filteredEmptyState: some View {
        ContentUnavailableView {
            Label("No Matches", systemImage: "line.3.horizontal.decrease.circle").font(.title2)
        } description: {
            Text("No history matches your filters. Try adjusting them.")
        } actions: {
            Button("Clear Filters") {
                withAnimation(.snappy) { timeRange = .all; selectedActions = [] }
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
            ForEach(SupplyHistoryTimeRange.allCases, id: \.self) { range in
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
                            Capsule().fill(timeRange == range ? Color.orange : Color(.tertiarySystemFill))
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
                ForEach(SupplyAction.allCases, id: \.self) { action in
                    actionChip(action.displayName, isSelected: selectedActions.contains(action)) {
                        withAnimation(.snappy) {
                            if selectedActions.contains(action) { selectedActions.remove(action) }
                            else { selectedActions.insert(action) }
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
                    Capsule().fill(isSelected ? Color.orange : Color(.tertiarySystemFill))
                )
        }
        .buttonStyle(.plain)
    }

    private var historySections: some View {
        ForEach(groupedLogs, id: \.date) { section in
            Section {
                ForEach(section.groups) { group in
                    SupplyHistoryRow(
                        group: group,
                        unit: unit,
                        user: userCache[group.displayLog.userId],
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
                    Text(section.date)
                        .font(.subheadline).fontWeight(.semibold).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(section.groups.count)")
                        .font(.caption).foregroundStyle(.tertiary)
                }
            }
        }
    }

    // MARK: - Data

    private func loadHistory() async {
        isLoading = true
        errorMessage = nil

        do {
            logs = try await SupplyService.shared.fetchLogs(forSupply: supplyId)

            let uniqueUserIds = Set(logs.map(\.userId))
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

// MARK: - History Row (matches ToolHistoryRow design)

struct SupplyHistoryRow: View {
    fileprivate let group: SupplyLogGroup
    var unit: String?
    var user: User?
    var onUserTap: ((UUID) -> Void)?

    private var log: SupplyLog { group.displayLog }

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

            Image(systemName: log.supplyAction.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(actionColor)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(actionColor.opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(group.collapsedDescription(unit: unit))
                    .font(.subheadline).fontWeight(.medium).foregroundStyle(.primary)

                HStack(spacing: 4) {
                    if let user {
                        Text(user.displayName)
                            .font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                        Text("·").font(.caption).foregroundStyle(.quaternary)
                    }
                    Text(timeDisplay)
                        .font(.caption).foregroundStyle(.secondary)
                }

                if !group.isCollapsed, let notes = log.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption).foregroundStyle(.tertiary).italic().lineLimit(2)
                }
            }

            Spacer(minLength: 8)
        }
        .padding(.vertical, 4)
    }

    private var timeDisplay: String {
        if group.isCollapsed {
            let cal = Calendar.current
            let start = group.earliestTimestamp
            let end = group.latestTimestamp
            if cal.isDate(start, inSameDayAs: end) {
                return "\(Formatters.timeShort.string(from: start))–\(Formatters.timeShort.string(from: end))"
            }
            return Formatters.timeShort.string(from: end)
        }
        return Formatters.timeShort.string(from: log.timestamp)
    }

    private var actionColor: Color {
        switch log.supplyAction {
        case .restock: return .green
        case .consume: return .orange
        case .created: return .blue
        case .updated, .adjust: return .gray
        case .deleted: return .red
        }
    }
}
