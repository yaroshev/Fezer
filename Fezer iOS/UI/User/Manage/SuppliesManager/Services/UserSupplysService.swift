import Foundation

// Simplified UserSuppliesService – purely local, no Supabase calls
@MainActor
class UserSuppliesService: ObservableObject {
    static let shared = UserSuppliesService()
    
    @Published var assignedSupplies: [Supply] = []
    @Published var isLoading = false
    @Published var error: String?
    
    private let supplyService = SupplyTrackingService.shared
    private init() {}
    
    // Refresh the "assigned" supplies list (demo: take first 3 supplies)
    func refreshAssignedSupplies() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let all = try await supplyService.fetchSupplies()
            // Demo filtering: supplies with assignedTo not nil
            assignedSupplies = all.filter { $0.assignedTo != nil }
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    // MARK: - Computed helpers used in UI
    var totalAssignedValue: Double { assignedSupplies.compactMap { $0.purchasePrice }.reduce(0, +) }
    var formattedTotalValue: String {
        let f = NumberFormatter(); f.numberStyle = .currency
        return f.string(from: NSNumber(value: totalAssignedValue)) ?? "$0.00"
    }
    var assignedSupplyCount: Int { assignedSupplies.count }
    var hasAssignedSupplies: Bool { !assignedSupplies.isEmpty }
    
    // MARK: - Return supplies (stub)
    func returnSupplies(_ supplies: [Supply]) async throws {
        // Mark supplies as available locally
        for var s in supplies {
            s.status = .available
            s.assignedTo = nil
            _ = try? await supplyService.updateSupply(s)
        }
        // Remove from assigned list
        assignedSupplies.removeAll { sup in supplies.contains(where: { $0.id == sup.id }) }
    }
} 