import SwiftUI

struct TimeManagerView: View {
    let user: User
    @EnvironmentObject private var tasksViewPresenter: TasksViewPresenter
    @StateObject private var clockManager = ClockInOutManager.shared
    @StateObject private var availabilityVM: MyAvailabilityViewModel
    @State private var selectedDate: Date = Date()
    @State private var displayedMonth: Date = Date()
    @State private var sessionsForMonth: [ClockInSession] = []
    @State private var isLoadingSessions = false
    @State private var activeSheet: ActiveSheet?

    enum ActiveSheet: Identifiable {
        case history, availability, clockIn, clockOut, sessionDetail(ClockInSession)
        var id: String {
            switch self {
            case .history: return "history"
            case .availability: return "availability"
            case .clockIn: return "clockIn"
            case .clockOut: return "clockOut"
            case .sessionDetail(let s): return "session-\(s.id)"
            }
        }
    }

    init(user: User) {
        self.user = user
        _availabilityVM = StateObject(wrappedValue: MyAvailabilityViewModel(user: user))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                calendarSection
                clockStatusSection
                    .padding(.top, 20)
                todaySessionsSection
                    .padding(.top, 20)
                quickActions
                    .padding(.top, 24)
                Spacer(minLength: 120)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Planner")
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom) {
            clockButton
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .history:
                HistoryView(user: user)
            case .availability:
                NavigationStack { MyAvailabilityView(user: user) }
            case .clockIn:
                ClockInFlowView(user: user)
            case .clockOut:
                ClockOutFlowView(user: user)
            case .sessionDetail(let session):
                SessionDetailView(session: session, user: user)
            }
        }
        .sheet(isPresented: $clockManager.showClockInFlow) {
            ClockInFlowView(user: user)
        }
        .sheet(isPresented: $clockManager.showClockOutFlow) {
            ClockOutFlowView(user: user)
        }
        .task { await loadSessions() }
        .onChange(of: displayedMonth) { _ in
            Task { await loadSessions() }
        }
    }

    // MARK: - Calendar

    private var calendarSection: some View {
        VStack(spacing: 0) {
            monthHeader
                .padding(.bottom, 12)
            weekdayHeader
                .padding(.bottom, 8)
            calendarGrid
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var monthHeader: some View {
        HStack {
            Button { shiftMonth(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 32)
            }
            Spacer()
            Text(monthYearString(displayedMonth))
                .font(.system(size: 17, weight: .semibold))
            Spacer()
            Button { shiftMonth(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 32)
            }
        }
    }

    private var weekdayHeader: some View {
        let symbols = Calendar.current.shortWeekdaySymbols
        let reordered = Array(symbols[1...]) + [symbols[0]]
        return HStack(spacing: 0) {
            ForEach(reordered, id: \.self) { sym in
                Text(sym.prefix(2).uppercased())
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarGrid: some View {
        let cal = Calendar.current
        let days = daysForMonth(displayedMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(days, id: \.self) { date in
                if let date {
                    CalendarDayCell(
                        date: date,
                        isToday: cal.isDateInToday(date),
                        isSelected: cal.isDate(date, inSameDayAs: selectedDate),
                        availability: availabilityFor(date),
                        sessionCount: sessionsFor(date).count,
                        hasActiveSession: sessionsFor(date).contains(where: \.isActive)
                    )
                    .onTapGesture { selectedDate = date }
                } else {
                    Color.clear.frame(height: 44)
                }
            }
        }
    }

    // MARK: - Clock Status

    private var clockStatusSection: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(clockManager.isClockedIn ? Color.green : Color(.tertiaryLabel))
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(clockManager.isClockedIn ? "Clocked In" : "Off the Clock")
                    .font(.system(size: 15, weight: .semibold))

                if clockManager.isClockedIn, let start = clockManager.clockInTime {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        Text(elapsedString(since: start, now: ctx.date))
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                } else {
                    Text(selectedDateLabel)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if clockManager.isClockedIn, let project = clockManager.currentProject {
                Text(project.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(.tertiarySystemFill)))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Day Sessions

    private var todaySessionsSection: some View {
        let daySessions = sessionsFor(selectedDate)
        let dayAvail = availabilityFor(selectedDate)
        let isToday = Calendar.current.isDateInToday(selectedDate)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(isToday ? "Today" : dayHeaderString(selectedDate))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                if let avail = dayAvail {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(avail.isAvailable ? Color.green : Color(.tertiaryLabel))
                            .frame(width: 6, height: 6)
                        Text(avail.isAvailable ? availTimeRange(avail) : "Unavailable")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }

            if daySessions.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 20))
                            .foregroundColor(Color(.quaternaryLabel))
                        Text("No sessions")
                            .font(.system(size: 13))
                            .foregroundColor(Color(.quaternaryLabel))
                    }
                    .padding(.vertical, 20)
                    Spacer()
                }
            } else {
                ForEach(daySessions) { session in
                    SessionRowCompact(session: session)
                        .onTapGesture { activeSheet = .sessionDetail(session) }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Quick Actions

    private var quickActions: some View {
        HStack(spacing: 12) {
            ActionChip(title: "Assignments", icon: "checklist") {
                tasksViewPresenter.present()
            }
            ActionChip(title: "History", icon: "clock.arrow.circlepath") {
                activeSheet = .history
            }
            ActionChip(title: "Availability", icon: "calendar.badge.clock") {
                activeSheet = .availability
            }
        }
    }

    // MARK: - Clock Button

    private var clockButton: some View {
        Button {
            if clockManager.isClockedIn {
                clockManager.startClockOutProcess()
            } else {
                clockManager.startClockInProcess()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: clockManager.isClockedIn ? "stop.circle.fill" : "play.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                Text(clockManager.isClockedIn ? "Clock Out" : "Clock In")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(clockManager.isClockedIn ? Color.red : Color.green)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Data Helpers

    private func loadSessions() async {
        isLoadingSessions = true
        sessionsForMonth = await clockManager.fetchUserSessions(for: user.id)
        isLoadingSessions = false
    }

    private func sessionsFor(_ date: Date) -> [ClockInSession] {
        let cal = Calendar.current
        return sessionsForMonth.filter { cal.isDate($0.clockInTime, inSameDayAs: date) }
    }

    private func availabilityFor(_ date: Date) -> Availability? {
        let cal = Calendar.current
        return availabilityVM.days.first { cal.isDate($0.date, inSameDayAs: date) }
    }

    private func daysForMonth(_ month: Date) -> [Date?] {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: month)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else { return [] }

        let weekday = cal.component(.weekday, from: firstOfMonth)
        let offset = (weekday - 2 + 7) % 7 // Monday = 0

        var days: [Date?] = Array(repeating: nil, count: offset)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                days.append(d)
            }
        }
        return days
    }

    private func shiftMonth(_ delta: Int) {
        let cal = Calendar.current
        if let newMonth = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = newMonth
        }
    }

    private func monthYearString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: date)
    }

    private func dayHeaderString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f.string(from: date)
    }

    private var selectedDateLabel: String {
        let cal = Calendar.current
        let sessions = sessionsFor(selectedDate)
        if cal.isDateInToday(selectedDate) {
            return sessions.isEmpty ? "Ready to work" : "\(sessions.count) session\(sessions.count == 1 ? "" : "s") today"
        }
        return sessions.isEmpty ? "No sessions" : "\(sessions.count) session\(sessions.count == 1 ? "" : "s")"
    }

    private func availTimeRange(_ avail: Availability) -> String {
        guard let start = avail.startTime, let end = avail.endTime else { return "Available" }
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return "\(f.string(from: start)) – \(f.string(from: end))"
    }

    private func elapsedString(since start: Date, now: Date) -> String {
        let interval = max(0, Int(now.timeIntervalSince(start)))
        let h = interval / 3600, m = (interval % 3600) / 60, s = interval % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

// MARK: - Calendar Day Cell

private struct CalendarDayCell: View {
    let date: Date
    let isToday: Bool
    let isSelected: Bool
    let availability: Availability?
    let sessionCount: Int
    let hasActiveSession: Bool

    var body: some View {
        VStack(spacing: 3) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 14, weight: isToday ? .bold : .regular))
                .foregroundColor(foreground)

            HStack(spacing: 2) {
                if let avail = availability, avail.isAvailable {
                    Circle().fill(Color.green).frame(width: 4, height: 4)
                }
                if sessionCount > 0 {
                    Circle().fill(hasActiveSession ? Color.orange : Color.blue).frame(width: 4, height: 4)
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
    }

    private var foreground: Color {
        if isToday { return .accentColor }
        let weekday = Calendar.current.component(.weekday, from: date)
        if weekday == 1 || weekday == 7 { return .secondary }
        return .primary
    }

    private var background: Color {
        if isSelected { return Color.accentColor.opacity(0.08) }
        return .clear
    }
}

// MARK: - Compact Session Row

private struct SessionRowCompact: View {
    let session: ClockInSession

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(session.isActive ? Color.orange : Color.blue)
                .frame(width: 3, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(timeRange)
                    .font(.system(size: 14, weight: .medium))
                Text(session.isActive ? "Active" : session.formattedDuration)
                    .font(.system(size: 12))
                    .foregroundColor(session.isActive ? .orange : .secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(.quaternaryLabel))
        }
        .padding(.vertical, 6)
    }

    private var timeRange: String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        let start = f.string(from: session.clockInTime)
        if let end = session.clockOutTime {
            return "\(start) – \(f.string(from: end))"
        }
        return "\(start) – now"
    }
}

// MARK: - Action Chip

private struct ActionChip: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                Text(title)
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }
}
