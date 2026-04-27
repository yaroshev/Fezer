import Foundation

extension Array where Element == Obj {
    var formattedTotalValue: String {
        let total = compactMap(\.purchasePrice).reduce(0, +)
        return Formatters.currency.string(from: NSNumber(value: total)) ?? "$0.00"
    }

    var availableTools: [Obj] { filter { $0.isAvailable } }
    var checkedOutTools: [Obj] { filter { $0.isCheckedOut } }
    var maintenanceTools: [Obj] { filter { $0.itemStatus == .maintenance } }
    var lostTools: [Obj] { filter { $0.itemStatus == .lost } }

    func filterByStatus(_ status: ItemStatus) -> [Obj] { filter { $0.itemStatus == status } }
    func sortedByName() -> [Obj] { sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
    func searchByName(_ query: String) -> [Obj] {
        query.isEmpty ? self : filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var toolCount: Int { filter { $0.isTool }.count }
}

extension Error {
    var isCancellationError: Bool {
        if self is CancellationError { return true }
        let ns = self as NSError
        return ns.code == NSURLErrorCancelled || (ns.domain == NSURLErrorDomain && ns.code == -999)
    }
}
