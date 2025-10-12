import SwiftUI

struct MonthView: View {
    let monthStart: Date // must be first day of month at 00:00
    let availabilities: [Date: Availability]
    @Binding var selectedDate: Date
    var onSelect: (Date) -> Void
    
    private var days: [Date] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: monthStart) else { return [] }
        var dates: [Date] = []
        for day in range {
            if let d = cal.date(byAdding: .day, value: day-1, to: monthStart) {
                dates.append(d)
            }
        }
        return dates
    }
    
    private var firstWeekdayOffset: Int {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: monthStart)
        return (weekday - cal.firstWeekday + 7) % 7
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // weekday labels
            let symbols = Calendar.current.shortWeekdaySymbols
            HStack {
                ForEach(symbols, id: \.self) { sym in
                    Text(sym.uppercased())
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            // grid
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                // leading blank cells
                ForEach(0..<firstWeekdayOffset, id: \.self) { _ in
                    Color.clear.frame(height: 34)
                }
                ForEach(days, id: \.self) { date in
                    DayNumberCell(
                        date: date,
                        isInCurrentMonth: true,
                        isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDate),
                        isAvailable: availabilities[date]?.isAvailable ?? false,
                        onTap: {
                            selectedDate = date
                            onSelect(date)
                        }
                    )
                }
            }
        }
    }
} 