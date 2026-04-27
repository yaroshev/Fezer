import SwiftUI

struct MonthPagerView: View {
    let startMonth: Date // first day of current month
    let months: [Date] // array of month start dates
    let availabilities: [Date: Availability]
    @Binding var selectedDate: Date
    var onMonthChange: (Date) -> Void
    var onSelectDate: (Date) -> Void
    
    var body: some View {
        TabView(selection: monthTagBinding) {
            ForEach(Array(months.enumerated()), id: \.offset) { idx, month in
                VStack(alignment: .leading, spacing: 12) {
                    Text(monthTitle(month))
                        .font(.title3).bold()
                        .frame(maxWidth: .infinity, alignment: .center)
                    MonthView(monthStart: month,
                              availabilities: availabilitiesForMonth(month),
                              selectedDate: $selectedDate,
                              onSelect: onSelectDate)
                    Spacer(minLength: 4)
                }
                .tag(idx)
            }
        }
        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        .onChange(of: monthTagBinding.wrappedValue) { _, idx in
            guard idx < months.count else { return }
            onMonthChange(months[idx])
        }
    }
    
    private func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: date)
    }
    
    private func availabilitiesForMonth(_ month: Date) -> [Date: Availability] {
        let cal = Calendar.current
        return availabilities.filter { cal.isDate($0.key, equalTo: month, toGranularity: .month) }
    }
    
    // bridge binding
    @State private var internalTag: Int = 0
    private var monthTagBinding: Binding<Int> {
        Binding<Int>(get: { internalTag }, set: { internalTag = $0 })
    }
} 