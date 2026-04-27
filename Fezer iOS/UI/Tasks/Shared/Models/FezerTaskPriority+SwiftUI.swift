import SwiftUI

extension FezerTaskPriority {
    var priorityColor: Color {
        switch self {
        case .low: return .green
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }
}
