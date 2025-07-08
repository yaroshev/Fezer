import Foundation
import Supabase

// MARK: - Availability Service
class AvailabilityService: ObservableObject {
    static let shared = AvailabilityService()
    private let supabase = SupabaseService.shared.supabaseClient
    private init() {}
    
    // Fetch availability for a user between dates
    func fetchAvailability(for userId: UUID, startDate: Date, endDate: Date) async throws -> [Availability] {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"; df.timeZone = .gmt
        let from = df.string(from: startDate)
        let to = df.string(from: endDate)
        let res = try await supabase.from("availability")
            .select()
            .eq("user_id", value: userId.uuidString)
            .gte("date", value: from)
            .lte("date", value: to)
            .execute()
        let decoded = try JSONDecoder().decode([AvailabilityResponse].self, from: res.data)
        return decoded.compactMap { $0.toAvailability() }
    }
    
    // Upsert list
    func upsertAvailability(_ entries: [Availability]) async throws {
        let inserts = entries.map { AvailabilityInsert(from: $0) }
        _ = try await supabase.from("availability").upsert(inserts, onConflict: "user_id,date").execute()
    }
    
    // Admin fetch all
    func fetchAllAvailability(startDate: Date, endDate: Date) async throws -> [Availability] {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"; df.timeZone = .gmt
        let from = df.string(from: startDate)
        let to = df.string(from: endDate)
        let res = try await supabase.from("availability")
            .select()
            .gte("date", value: from)
            .lte("date", value: to)
            .execute()
        let decoded = try JSONDecoder().decode([AvailabilityResponse].self, from: res.data)
        return decoded.compactMap { $0.toAvailability() }
    }
} 