import SwiftUI

struct TimeManagerView: View {
    let user: User
    @EnvironmentObject private var tasksViewPresenter: TasksViewPresenter
    @StateObject private var availabilityVM: MyAvailabilityViewModel
    @State private var selectedDate: Date = Date()
    @State private var displayedMonth: Date = Date()
    @State private var activeSheet: ActiveSheet?

    enum ActiveSheet: Identifiable {
        case availability
        var id: String {
            switch self {
            case .availability: return "availability"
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
                dayOverviewSection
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
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .availability:
                NavigationStack { MyAvailabilityView(user: user) }
            }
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
                        availability: availabilityFor(date)
                    )
                    .onTapGesture { selectedDate = date }
                } else {
                    Color.clear.frame(height: 44)
                }
            }
        }
    }

    // MARK: - Day overview

    private var dayOverviewSection: some View {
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

            Text("Set availability in the calendar section below, or use Availability from quick actions.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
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
            ActionChip(title: "Availability", icon: "calendar.badge.clock") {
                activeSheet = .availability
            }
        }
    }

    // MARK: - Data Helpers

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

    private func availTimeRange(_ avail: Availability) -> String {
        guard let start = avail.startTime, let end = avail.endTime else { return "Available" }
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return "\(f.string(from: start)) – \(f.string(from: end))"
    }
}

// MARK: - Calendar Day Cell

private struct CalendarDayCell: View {
    let date: Date
    let isToday: Bool
    let isSelected: Bool
    let availability: Availability?

    var body: some View {
        VStack(spacing: 3) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 14, weight: isToday ? .bold : .regular))
                .foregroundColor(foreground)

            HStack(spacing: 2) {
                if let avail = availability, avail.isAvailable {
                    Circle().fill(Color.green).frame(width: 4, height: 4)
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
