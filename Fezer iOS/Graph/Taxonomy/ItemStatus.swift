import SwiftUI

// ============================================================================
// ITEM STATUS — Shared status enum for tools and supplies.
// Maps directly to api.object.status column values.
// ============================================================================

enum ItemStatus: String, Codable, CaseIterable, Hashable {
    case available = "available"
    case checkedOut = "checked-out"
    case maintenance = "maintenance"
    case lost = "lost"
    case low = "low"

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

    var color: Color {
        switch self {
        case .available: return .green
        case .checkedOut: return .orange
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1)
        case .lost: return .red
        case .low: return .orange
        }
    }

    var sortRank: Int {
        switch self {
        case .available: return 0
        case .checkedOut: return 1
        case .low: return 2
        case .maintenance: return 3
        case .lost: return 4
        }
    }

    static let supplyRelevant: [ItemStatus] = [.available, .low]
    static let toolRelevant: [ItemStatus] = [.available, .checkedOut, .maintenance, .lost]
}

typealias ToolStatus = ItemStatus
typealias SupplyStatus = ItemStatus

// MARK: - Supply Compartment Progress

struct SupplyCompartmentProgress {
    let fullContainersRemaining: Int
    let partialEquivalent: Double
    let totalContainers: Int
    let perContainerCapacity: Int
    let unitLabel: String

    var compactDisplay: String {
        if partialEquivalent > 0.01, partialEquivalent < 0.99 {
            let frac = fractionChar(partialEquivalent)
            return "\(fullContainersRemaining)\(frac)/\(totalContainers) \(unitLabel)"
        }
        if partialEquivalent >= 0.99 {
            return "\(fullContainersRemaining + 1)/\(totalContainers) \(unitLabel)"
        }
        return "\(fullContainersRemaining)/\(totalContainers) \(unitLabel)"
    }

    var ultraCompactDisplay: String {
        if partialEquivalent > 0.01, partialEquivalent < 0.99 {
            let frac = fractionChar(partialEquivalent)
            return "\(fullContainersRemaining)\(frac)/\(totalContainers)"
        }
        if partialEquivalent >= 0.99 {
            return "\(fullContainersRemaining + 1)/\(totalContainers)"
        }
        return "\(fullContainersRemaining)/\(totalContainers)"
    }

    private func fractionChar(_ f: Double) -> String {
        if f <= 0.15 { return "¼" }
        if f <= 0.35 { return "⅓" }
        if f <= 0.65 { return "½" }
        if f <= 0.85 { return "⅔" }
        return "¾"
    }
}
