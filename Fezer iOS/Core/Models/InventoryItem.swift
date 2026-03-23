import Foundation

// MARK: - Item Status

enum ItemStatus: String, Codable, CaseIterable, Hashable {
    case available = "available"
    case checkedOut = "checked-out"
    case maintenance = "maintenance"
    case lost = "lost"
    case low = "low"  // Supply-only: needs restock / low stock

    var displayName: String {
        switch self {
        case .available: return "Available"
        case .checkedOut: return "In Use"
        case .maintenance: return "Maintenance"
        case .lost: return "Missing"
        case .low: return "Low Stock"
        }
    }

    var compactName: String {
        switch self {
        case .available: return "Available"
        case .checkedOut: return "In Use"
        case .maintenance: return "Maint"
        case .lost: return "Missing"
        case .low: return "Low"
        }
    }

    var statusColorName: String {
        switch self {
        case .available: return "green"
        case .checkedOut: return "orange"
        case .maintenance: return "amber"
        case .lost: return "red"
        case .low: return "orange"
        }
    }

    var icon: String {
        switch self {
        case .available: return "checkmark.circle"
        case .checkedOut: return "person.circle"
        case .maintenance: return "wrench"
        case .lost: return "questionmark.circle"
        case .low: return "exclamationmark.triangle"
        }
    }

    /// Statuses for supplies (consumables): available and low stock.
    static let supplyRelevant: [ItemStatus] = [.available, .low]

    /// Statuses for tools (equipment). Low stock is supply-only.
    static let toolRelevant: [ItemStatus] = [.available, .checkedOut, .maintenance, .lost]
}

typealias ToolStatus = ItemStatus
typealias SupplyStatus = ItemStatus

// MARK: - Inventory Item Protocol

protocol InventoryItem: Identifiable, Codable, Hashable {
    var id: UUID { get }
    var name: String { get set }
    var qrCode: String? { get set }
    var status: ItemStatus { get set }
    var assignedTo: UUID? { get set }
    var category: String? { get set }
    var purchasePrice: Double? { get set }
    var serialNumber: String? { get set }
    var projectId: UUID? { get set }
    var createdAt: Date { get }
    var projectName: String? { get set }
    var projectLocation: String? { get set }
}

extension InventoryItem {
    var isAvailable: Bool { status == .available }
    var isCheckedOut: Bool { status == .checkedOut }

    var formattedPrice: String {
        guard let price = purchasePrice else { return "N/A" }
        return Formatters.currency.string(from: NSNumber(value: price)) ?? String(format: "$%.2f", price)
    }

    var displayProjectInfo: String {
        if let name = projectName {
            if let location = projectLocation { return "\(name) • \(location)" }
            return name
        }
        return "No Project Assigned"
    }
}

// MARK: - Shared Formatters

enum Formatters {
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let iso8601Basic: ISO8601DateFormatter = {
        ISO8601DateFormatter()
    }()

    static let currency: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale.current
        return f
    }()

    static let dateMedium: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static let timeShort: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    static let dateTimeShort: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    static func parseISO8601(_ string: String) -> Date {
        iso8601.date(from: string) ?? iso8601Basic.date(from: string) ?? Date()
    }

    /// Supabase/Postgres often returns fractional seconds; try that before plain ISO8601.
    static func parseISO8601Optional(_ string: String) -> Date? {
        iso8601.date(from: string) ?? iso8601Basic.date(from: string)
    }

    static let dateOnly: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    static func parseDateOnly(_ string: String) -> Date? {
        dateOnly.date(from: string)
    }
}
