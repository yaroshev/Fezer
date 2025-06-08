import Foundation

// MARK: - Array Extension for Tool Operations
extension Array where Element == Tool {
    /// Formatted total value of all tools in the array
    var formattedTotalValue: String {
        let total = self.compactMap { $0.purchasePrice }.reduce(0, +)
        return String(format: "$%.0f", total)
    }
    
    /// Filter tools that are available
    var availableTools: [Tool] {
        return self.filter { $0.status == .available }
    }
    
    /// Filter tools that are checked out
    var checkedOutTools: [Tool] {
        return self.filter { $0.status == .checkedOut }
    }
    
    /// Filter tools that are in maintenance
    var maintenanceTools: [Tool] {
        return self.filter { $0.status == .maintenance }
    }
    
    /// Filter tools that are lost
    var lostTools: [Tool] {
        return self.filter { $0.status == .lost }
    }
} 