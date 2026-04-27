import Foundation

// ============================================================================
// FORMATTERS — Shared date/number formatters used across the app.
// ============================================================================

enum Formatters {
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let iso8601Basic: ISO8601DateFormatter = { ISO8601DateFormatter() }()

    static let currency: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale.current
        return f
    }()

    static let dateMedium: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .none; return f
    }()

    static let timeShort: DateFormatter = {
        let f = DateFormatter(); f.timeStyle = .short; return f
    }()

    static let dateTimeShort: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .short; f.timeStyle = .short; return f
    }()

    static func parseISO8601(_ string: String) -> Date {
        iso8601.date(from: string) ?? iso8601Basic.date(from: string) ?? Date()
    }

    static func parseISO8601Optional(_ string: String) -> Date? {
        iso8601.date(from: string) ?? iso8601Basic.date(from: string)
    }

    static let dateOnly: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "UTC"); return f
    }()

    static func parseDateOnly(_ string: String) -> Date? { dateOnly.date(from: string) }

    /// Local calendar day `yyyy-MM-dd` (rosters, attendance shifts).
    static func calendarDayISO(in date: Date = Date(), timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
