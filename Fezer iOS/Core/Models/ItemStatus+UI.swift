import SwiftUI

extension ItemStatus {
    /// Semantic color scheme: green=ready, orange=in use, amber=needs repair, red=critical/missing, low=alert
    var color: Color {
        switch self {
        case .available: return .green
        case .checkedOut: return .orange
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1)  // amber
        case .lost: return .red
        case .low: return .orange
        }
    }

    /// Stable ordering for inventory lists: Available → In Use → Low → Maintenance → Missing.
    var sortRank: Int {
        switch self {
        case .available: return 0
        case .checkedOut: return 1
        case .low: return 2
        case .maintenance: return 3
        case .lost: return 4
        }
    }
}

