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
    
    func filterByStatus(_ status: ToolStatus) -> [Tool] {
        return self.filter { $0.status == status }
    }
    
    func sortedByName() -> [Tool] {
        return self.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    
    func searchByName(_ query: String) -> [Tool] {
        if query.isEmpty {
            return self
        }
        return self.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }
}

// MARK: - Task Cancellation Utilities
extension Error {
    /// Check if this error represents a cancelled operation
    var isCancellationError: Bool {
        if self is CancellationError {
            return true
        }
        
        let nsError = self as NSError
        return nsError.code == NSURLErrorCancelled || nsError.domain == NSURLErrorDomain && nsError.code == -999
    }
} 