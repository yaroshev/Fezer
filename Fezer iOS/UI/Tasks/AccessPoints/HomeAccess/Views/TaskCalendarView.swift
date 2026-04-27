import SwiftUI

// MARK: - Task Calendar View (replaces "Next" list with a schedule overview)

struct TaskCalendarView: View {
    let tasks: [TaskDetailed]
    let onTaskTap: (TaskDetailed) -> Void
    let onTaskUpdate: () -> Void

    @State private var selectedDate: Date = Date()
    @State private var displayedMonth: Date = Date()

    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
    private let barHeight: CGFloat = 18
    private let maxBarsPerWeek = 3

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                calendarCard
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                selectedDaySection
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                Spacer(minLength: 100)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Calendar Card

    private var calendarCard: some View {
        VStack(spacing: 0) {
            monthHeader
                .padding(.bottom, 12)
            weekdayHeader
                .padding(.bottom, 6)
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
                    .contentShape(Rectangle())
            }
            Spacer()
            Text(monthYearString(displayedMonth))
                .font(.system(size: 17, weight: .semibold))
            Spacer()
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    displayedMonth = Date()
                    selectedDate = Date()
                }
            } label: {
                Text("Today")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.blue)
            }
            .opacity(cal.isDate(displayedMonth, equalTo: Date(), toGranularity: .month) ? 0 : 1)

            Button { shiftMonth(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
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

    // MARK: - Calendar Grid (weeks with event bars)

    private var calendarGrid: some View {
        let weeks = weeksForMonth(displayedMonth)
        return VStack(spacing: 2) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                weekRow(week)
            }
        }
    }

    private func weekRow(_ week: [Date?]) -> some View {
        let weekDates = week.compactMap { $0 }
        let bars = barsForWeek(weekDates)

        return VStack(spacing: 1) {
            HStack(spacing: 2) {
                ForEach(0..<7, id: \.self) { col in
                    dayCell(week[col])
                }
            }

            if !bars.isEmpty {
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(height: CGFloat(min(bars.count, maxBarsPerWeek)) * (barHeight + 2))

                    ForEach(Array(bars.prefix(maxBarsPerWeek).enumerated()), id: \.offset) { row, bar in
                        barView(bar: bar, weekDates: weekDates)
                            .offset(y: CGFloat(row) * (barHeight + 2))
                    }
                }
                .padding(.horizontal, 2)

                if bars.count > maxBarsPerWeek {
                    Text("+\(bars.count - maxBarsPerWeek) more")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)
                }
            }
        }
    }

    private func dayCell(_ date: Date?) -> some View {
        Group {
            if let date {
                let isToday = cal.isDateInToday(date)
                let isSelected = cal.isDate(date, inSameDayAs: selectedDate)
                let dayTasks = tasksForDay(date)
                let hasSingleDayTasks = dayTasks.contains { !isMultiDay($0) }

                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedDate = date
                    }
                } label: {
                    VStack(spacing: 3) {
                        Text("\(cal.component(.day, from: date))")
                            .font(.system(size: 14, weight: isToday ? .bold : .regular))
                            .foregroundColor(dayForeground(date, isToday: isToday, isSelected: isSelected))

                        Circle()
                            .fill(hasSingleDayTasks ? Color.blue : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Color.blue.opacity(0.12) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? Color.blue.opacity(0.4) : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(height: 40)
            }
        }
    }

    // MARK: - Multi-day Bars

    private struct WeekBar: Identifiable {
        let id: UUID
        let task: TaskDetailed
        let startCol: Int
        let endCol: Int // inclusive
        let continuesBefore: Bool
        let continuesAfter: Bool
    }

    private func barsForWeek(_ weekDates: [Date]) -> [WeekBar] {
        guard let weekStart = weekDates.first, let weekEnd = weekDates.last else { return [] }
        let weekStartDay = cal.startOfDay(for: weekStart)
        let weekEndDay = cal.startOfDay(for: weekEnd)

        let spanning = tasks.filter { isMultiDay($0) }.filter { task in
            guard let ts = task.startDate, let td = task.dueDate else { return false }
            let taskStart = cal.startOfDay(for: ts)
            let taskEnd = cal.startOfDay(for: td)
            return taskStart <= weekEndDay && taskEnd >= weekStartDay
        }

        return spanning.map { task in
            let taskStart = cal.startOfDay(for: task.startDate!)
            let taskEnd = cal.startOfDay(for: task.dueDate!)

            let clampedStart = max(taskStart, weekStartDay)
            let clampedEnd = min(taskEnd, weekEndDay)

            let startCol = weekDates.firstIndex(where: { cal.isDate($0, inSameDayAs: clampedStart) }) ?? 0
            let endCol = weekDates.firstIndex(where: { cal.isDate($0, inSameDayAs: clampedEnd) }) ?? (weekDates.count - 1)

            return WeekBar(
                id: task.id,
                task: task,
                startCol: startCol,
                endCol: endCol,
                continuesBefore: taskStart < weekStartDay,
                continuesAfter: taskEnd > weekEndDay
            )
        }
        .sorted { $0.startCol < $1.startCol || ($0.startCol == $1.startCol && ($0.endCol - $0.startCol) > ($1.endCol - $1.startCol)) }
    }

    private func barView(bar: WeekBar, weekDates: [Date]) -> some View {
        GeometryReader { geo in
            let totalWidth = geo.size.width
            let colWidth = totalWidth / 7
            let leading = colWidth * CGFloat(bar.startCol) + (bar.continuesBefore ? 0 : 3)
            let trailing = colWidth * CGFloat(bar.endCol + 1) - (bar.continuesAfter ? 0 : 3)
            let barWidth = max(trailing - leading, 20)

            Button {
                onTaskTap(bar.task)
            } label: {
                HStack(spacing: 3) {
                    Circle()
                        .fill(priorityColor(bar.task.priority))
                        .frame(width: 5, height: 5)
                    Text(bar.task.title)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 5)
                .frame(width: barWidth, height: barHeight, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: bar.continuesBefore || bar.continuesAfter ? 2 : 5, style: .continuous)
                        .fill(priorityColor(bar.task.priority).opacity(0.15))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: bar.continuesBefore || bar.continuesAfter ? 2 : 5, style: .continuous)
                        .stroke(priorityColor(bar.task.priority).opacity(0.3), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
            .offset(x: leading)
        }
        .frame(height: barHeight)
    }

    // MARK: - Selected Day Section

    private var selectedDaySection: some View {
        let dayTasks = tasksForDay(selectedDate)
        let isToday = cal.isDateInToday(selectedDate)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(isToday ? "Today" : dayHeaderString(selectedDate))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("\(dayTasks.count) task\(dayTasks.count == 1 ? "" : "s")")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }

            if dayTasks.isEmpty {
                emptyDayView
            } else {
                ForEach(dayTasks) { task in
                    calendarTaskRow(task)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var emptyDayView: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.system(size: 28))
                .foregroundColor(Color(.quaternaryLabel))
            Text("Nothing scheduled")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Color(.quaternaryLabel))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private func calendarTaskRow(_ task: TaskDetailed) -> some View {
        Button { onTaskTap(task) } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(priorityColor(task.priority))
                    .frame(width: 3, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if let projectName = task.projectName {
                            Text(projectName)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        if isMultiDay(task) {
                            dateRangeBadge(task)
                        } else if let due = task.dueDate {
                            Text(timeString(due))
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()

                statusBadge(task.status)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(.quaternaryLabel))
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func dateRangeBadge(_ task: TaskDetailed) -> some View {
        let start = task.startDate.map(shortDateString) ?? "?"
        let end = task.dueDate.map(shortDateString) ?? "?"
        return Text("\(start) → \(end)")
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(priorityColor(task.priority))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule().fill(priorityColor(task.priority).opacity(0.1))
            )
    }

    private func statusBadge(_ status: FezerTaskStatus) -> some View {
        let color: Color = {
            switch status {
            case .upcoming: return .orange
            case .active: return .blue
            case .onHold: return .yellow
            case .completed: return .green
            case .cancelled: return .red
            case .pendingCompletionReview: return .teal
            }
        }()
        return Text(status.displayName)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.1)))
    }

    // MARK: - Data Helpers

    private func tasksForDay(_ date: Date) -> [TaskDetailed] {
        let day = cal.startOfDay(for: date)
        return tasks.filter { task in
            let taskStart = task.startDate.map { cal.startOfDay(for: $0) }
            let taskEnd = task.dueDate.map { cal.startOfDay(for: $0) }

            if let s = taskStart, let e = taskEnd {
                return day >= s && day <= e
            }
            if let s = taskStart { return cal.isDate(s, inSameDayAs: day) }
            if let e = taskEnd { return cal.isDate(e, inSameDayAs: day) }
            return false
        }
        .sorted { ($0.priority.sortOrder, $0.title) > ($1.priority.sortOrder, $1.title) }
    }

    private func isMultiDay(_ task: TaskDetailed) -> Bool {
        guard let s = task.startDate, let d = task.dueDate else { return false }
        return !cal.isDate(s, inSameDayAs: d)
    }

    private func weeksForMonth(_ month: Date) -> [[Date?]] {
        let comps = cal.dateComponents([.year, .month], from: month)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else { return [] }

        let weekday = cal.component(.weekday, from: firstOfMonth)
        let offset = (weekday - 2 + 7) % 7

        var allDays: [Date?] = Array(repeating: nil, count: offset)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                allDays.append(d)
            }
        }
        while allDays.count % 7 != 0 { allDays.append(nil) }

        return stride(from: 0, to: allDays.count, by: 7).map { Array(allDays[$0..<min($0 + 7, allDays.count)]) }
    }

    private func shiftMonth(_ delta: Int) {
        withAnimation(.easeInOut(duration: 0.25)) {
            if let m = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
                displayedMonth = m
            }
        }
    }

    // MARK: - Formatting

    private func dayForeground(_ date: Date, isToday: Bool, isSelected: Bool) -> Color {
        if isToday { return .blue }
        if isSelected { return .primary }
        let wd = cal.component(.weekday, from: date)
        return (wd == 1 || wd == 7) ? .secondary : .primary
    }

    private func priorityColor(_ priority: FezerTaskPriority) -> Color {
        switch priority {
        case .extreme, .urgent: return .red
        case .high: return .orange
        case .medium: return .blue
        case .low: return .green
        }
    }

    private func monthYearString(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "LLLL yyyy"; return f.string(from: date)
    }

    private func dayHeaderString(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "EEEE, MMM d"; return f.string(from: date)
    }

    private func shortDateString(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "MMM d"; return f.string(from: date)
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "h:mm a"; return f.string(from: date)
    }
}
