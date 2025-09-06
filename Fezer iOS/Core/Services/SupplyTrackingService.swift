import Foundation
import Supabase

// MARK: - Supply Tracking Service (basic in-memory stub)
// This simplified implementation keeps an in-memory cache so the app can compile and run.
// Replace with real Supabase integration as needed.
@MainActor
class SupplyTrackingService: ObservableObject {
    static let shared = SupplyTrackingService()
    
    private var supplies: [Supply] = Supply.sampleSupplies()
    private var logs: [SupplyLog] = []
    
    // Dummy supabase client so existing imports compile (not used here)
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Supply Operations
    func fetchSupplies() async throws -> [Supply] {
        return supplies
    }
    
    func fetchSupply(byId id: UUID) async throws -> Supply? {
        return supplies.first { $0.id == id }
    }
    
    func fetchSupply(byQRCode qrCode: String) async throws -> Supply? {
        return supplies.first { $0.qrCode == qrCode }
    }
    
    func addSupply(_ supply: Supply) async throws -> Supply {
        supplies.append(supply)
        return supply
    }
    
    func addSupplies(_ newSupplies: [Supply]) async throws -> [Supply] {
        supplies.append(contentsOf: newSupplies)
        return newSupplies
    }
    
    func updateSupply(_ supply: Supply) async throws -> Supply {
        if let idx = supplies.firstIndex(where: { $0.id == supply.id }) {
            supplies[idx] = supply
        } else {
            supplies.append(supply)
        }
        return supply
    }
    
    // MARK: - Logs
    func fetchSupplyLogs(for userId: UUID) async throws -> [SupplyLog] {
        return logs.filter { $0.userId == userId }
    }
    
    func addSupplyLog(_ log: SupplyLog) async throws {
        logs.append(log)
    }
    
    // MARK: - Batch stubs used by scanner logic
    struct BatchResult {
        let tools: [Supply]
        let message: String
    }
    
    func batchCheckOutSupplies(_ supplies: [Supply], to userId: UUID, notes: String, location: String) async throws -> BatchResult {
        // Simulate assigning supplies to user
        for i in 0..<supplies.count {
            var s = supplies[i]
            s.status = .checkedOut
            s.assignedTo = userId
            _ = try await updateSupply(s)
        }
        return BatchResult(tools: supplies, message: "Checked out \(supplies.count) supplies.")
    }
    
    func batchCheckInSupplies(_ supplies: [Supply], by userId: UUID, notes: String, location: String) async throws -> BatchResult {
        var updated:[Supply]=[]
        for supply in supplies {
            var s = supply
            s.status = .available
            s.assignedTo = nil
            _ = try await updateSupply(s)
            updated.append(s)
        }
        return BatchResult(tools: updated, message: "Checked in \(updated.count) supplies.")
    }
} 