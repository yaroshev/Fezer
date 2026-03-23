import Foundation

extension Array where Element == Tool {
    var formattedTotalValue: String {
        let total = compactMap(\.purchasePrice).reduce(0, +)
        return Formatters.currency.string(from: NSNumber(value: total)) ?? "$0.00"
    }

    var availableTools: [Tool] { filter { $0.status == .available } }
    var checkedOutTools: [Tool] { filter { $0.status == .checkedOut } }
    var maintenanceTools: [Tool] { filter { $0.status == .maintenance } }
    var lostTools: [Tool] { filter { $0.status == .lost } }

    func filterByStatus(_ status: ItemStatus) -> [Tool] { filter { $0.status == status } }
    func sortedByName() -> [Tool] { sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
    func searchByName(_ query: String) -> [Tool] {
        query.isEmpty ? self : filter { $0.name.localizedCaseInsensitiveContains(query) }
    }
}

extension Error {
    var isCancellationError: Bool {
        if self is CancellationError { return true }
        let ns = self as NSError
        return ns.code == NSURLErrorCancelled || (ns.domain == NSURLErrorDomain && ns.code == -999)
    }
}
