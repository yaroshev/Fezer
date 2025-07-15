import Foundation
import SwiftUI

@MainActor
class MyAvailabilityViewModel: ObservableObject {
    @Published var days: [Availability] = []
    @Published private(set) var months: [Date] = []
    @Published var loading = false
    @Published var errorMessage: String?
    
    private let user: User
    private let service = AvailabilityService.shared
    private static let calendar = Calendar.current
    /// Returns the Monday of the week that contains the given date (at 00:00).
    private static func startOfISOWeek(for date: Date) -> Date {
        let cal = Calendar.current
        // Start from midnight of the provided date to avoid time-component differences.
        let midnight = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: midnight) // Sunday = 1, Monday = 2, ...
        // How many days have passed since Monday (0 for Monday, 6 for Sunday)
        let daysFromMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysFromMonday, to: midnight) ?? midnight
    }
    
    // MARK: Defaults
    @AppStorage("defaultAvailabilityStart") private var defaultStartSec: Double = 7 * 3600
    @AppStorage("defaultAvailabilityEnd") private var defaultEndSec: Double = 15 * 3600 + 30 * 60
    @AppStorage("alwaysAvailable") var alwaysAvailable: Bool = false
    
    private var defaultStartDate: Date { Date(timeIntervalSince1970: defaultStartSec) }
    private var defaultEndDate: Date { Date(timeIntervalSince1970: defaultEndSec) }
    
    // The first date of the currently displayed 2-week range
    @Published private(set) var rangeStart: Date = Calendar.current.startOfDay(for: Date())
    
    // Cache of all fetched availability entries so we can rebuild ranges quickly
    private var fetchedCache: [Availability] = []
    
    // Snapshot of days last submitted by user (or initially loaded)
    var lastSubmittedDays: [Availability] = []
    
    init(user: User) {
        self.user = user
        // Build initial placeholder range so UI is never empty. We want the two-week view to
        // always begin on a Monday so the grid aligns with the weekday header.
        let start = Self.startOfISOWeek(for: Date())
        self.rangeStart = start
        self.days = Self.buildFullRange(start: start, userId: user.id, fetched: [])
        self.months = Self.buildMonths(start: start)
        Task { await load() }
    }
    
    func load() async {
        loading = true
        defer { loading = false }
        do {
            let start = Self.startOfISOWeek(for: Date())
            let end = Self.calendar.date(byAdding: .month, value: 5, to: start) ?? start
            let fetched = try await service.fetchAvailability(for: user.id, startDate: start, endDate: end)
            self.fetchedCache = fetched
            self.rangeStart = start
            let full = Self.buildFullRange(start: start, userId: user.id, fetched: fetched)
            days = full
            lastSubmittedDays = full
            if alwaysAvailable {
                applyAlwaysDefault()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private static func buildFullRange(start: Date, userId: UUID, fetched: [Availability]) -> [Availability] {
        var map = Dictionary(uniqueKeysWithValues: fetched.map { ($0.date.stripTime(), $0) })
        var result: [Availability] = []
        for offset in 0..<14 {
            if let date = calendar.date(byAdding: .day, value: offset, to: start) {
                let key = date.stripTime()
                if let existing = map[key] {
                    result.append(existing)
                } else {
                    var avail = Availability(userId: userId, date: date, isAvailable: false)
                    let wk = calendar.component(.weekday, from: date)
                    if wk >= 2 && wk <= 6 { // Mon-Fri
                        avail.isAvailable = true
                        let defaultStart = mergeStatic(date: date, seconds: 7*3600)
                        let defaultEnd = mergeStatic(date: date, seconds: 15*3600 + 30*60)
                        avail.startTime = defaultStart
                        avail.endTime = defaultEnd
                    }
                    result.append(avail)
                }
            }
        }
        return result
    }
    
    func toggle(day: Availability) {
        guard let index = days.firstIndex(where: { $0.date == day.date }) else { return }
        days[index].isAvailable.toggle()
        days[index].updatedAt = Date()
        Task { try? await save([days[index]]) }
    }
    
    func set(timeRange: (Date, Date), for day: Availability, overtime: Bool) {
        guard let index = days.firstIndex(where: { $0.date == day.date }) else { return }
        days[index].isAvailable = true
        days[index].startTime = timeRange.0
        days[index].endTime = timeRange.1
        days[index].overtime = overtime
        days[index].updatedAt = Date()
        Task { try? await save([days[index]]) }
    }
    
    func update(day: Availability) {
        guard let index = days.firstIndex(where: { $0.date == day.date }) else { return }
        days[index] = day
        Task { try? await save([day]) }
    }
    
    private func save(_ entries: [Availability]) async throws {
        try await service.upsertAvailability(entries)
    }
    
    // MARK: - Summary for widget
    var summaryText: String {
        let filled = days.filter { $0.isAvailable }.count
        return "\(filled)/14 days set"
    }
    
    // MARK: - Bulk Helpers
    func markAllAvailable() {
        days = days.map { day in
            var d = day
            d.isAvailable = true
            d.startTime = merge(date: d.date, time: defaultStartDate)
            d.endTime = merge(date: d.date, time: defaultEndDate)
            d.updatedAt = Date()
            return d
        }
        Task { try? await save(days) }
    }
    
    func markWeekdaysOnly() {
        days = days.map { day in
            var d = day
            let weekday = Calendar.current.component(.weekday, from: d.date)
            if weekday == 1 || weekday == 7 { // Sunday(1) Saturday(7)
                d.isAvailable = false
                d.startTime = nil
                d.endTime = nil
            } else {
                d.isAvailable = true
                d.startTime = merge(date: d.date, time: defaultStartDate)
                d.endTime = merge(date: d.date, time: defaultEndDate)
            }
            d.updatedAt = Date()
            return d
        }
        Task { try? await save(days) }
    }
    
    func clearAll() {
        days = days.map { day in
            var d = day
            d.isAvailable = false
            d.startTime = nil
            d.endTime = nil
            d.updatedAt = Date()
            return d
        }
        Task { try? await save(days) }
    }
    
    // MARK: Single default mark
    func markAvailableDefault(for day: Availability) {
        guard let index = days.firstIndex(where: { $0.date == day.date }) else { return }
        days[index].isAvailable = true
        days[index].startTime = merge(date: day.date, time: defaultStartDate)
        days[index].endTime = merge(date: day.date, time: defaultEndDate)
        days[index].updatedAt = Date()
        Task { try? await save([days[index]]) }
    }
    
    private func merge(date: Date, time: Date) -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour,.minute,.second], from: time)
        return cal.date(bySettingHour: comps.hour ?? 0, minute: comps.minute ?? 0, second: comps.second ?? 0, of: date) ?? date
    }
    
    private static func buildMonths(start: Date) -> [Date] {
        var arr: [Date] = []
        let cal = Calendar.current
        let firstMonthStart = cal.date(from: cal.dateComponents([.year, .month], from: start))!
        for i in 0..<6 {
            if let m = cal.date(byAdding: .month, value: i, to: firstMonthStart) {
                arr.append(m)
            }
        }
        return arr
    }
    
    func mark(monthStart: Date, option: BulkOption) {
        let cal = Calendar.current
        for (idx, day) in days.enumerated() where cal.isDate(day.date, equalTo: monthStart, toGranularity: .month) {
            switch option {
            case .all:
                days[idx].isAvailable = true
                days[idx].startTime = merge(date: day.date, time: defaultStartDate)
                days[idx].endTime = merge(date: day.date, time: defaultEndDate)
            case .weekdays:
                let wk = cal.component(.weekday, from: day.date)
                if wk != 1 && wk != 7 {
                    days[idx].isAvailable = true
                    days[idx].startTime = merge(date: day.date, time: defaultStartDate)
                    days[idx].endTime = merge(date: day.date, time: defaultEndDate)
                } else {
                    days[idx].isAvailable = false
                }
            case .clear:
                days[idx].isAvailable = false
            }
            days[idx].updatedAt = Date()
        }
        Task { try? await save(days) }
    }
    
    enum BulkOption { case all, weekdays, clear }
    
    func applyAlwaysDefault() {
        if alwaysAvailable {
            markAllAvailable()
        }
    }
    
    private static func mergeStatic(date: Date, seconds: Int) -> Date {
        let cal = Calendar.current
        let comps = DateComponents(hour: seconds/3600, minute: (seconds/60)%60, second: seconds % 60)
        return cal.date(bySettingHour: comps.hour ?? 0, minute: comps.minute ?? 0, second: comps.second ?? 0, of: date) ?? date
    }
    
    // MARK: - Range Navigation
    func shiftRange(byWeeks weeks: Int) {
        let cal = Calendar.current
        guard let newStart = cal.date(byAdding: .day, value: weeks * 7, to: rangeStart) else { return }
        rangeStart = cal.startOfDay(for: newStart)
        days = Self.buildFullRange(start: rangeStart, userId: user.id, fetched: fetchedCache)
    }
    
    // Call when user submits availability
    func markSubmitted() {
        lastSubmittedDays = days
    }
}

private extension Date {
    func stripTime() -> Date {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: self)
        return Calendar.current.date(from: comps)!
    }
} 
