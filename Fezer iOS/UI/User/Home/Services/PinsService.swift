import Foundation
import Supabase

final class PinsService {
    static let shared = PinsService()
    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    struct PinInsert: Codable {
        let id: String
        let pin_type: String
        let icon: String?
        let location: String?
        let latitude: Double
        let longitude: Double
        let color: String?
        let created_by: String
    }

    struct PinUpdate: Codable {
        let icon: String?
        let color: String?
        let location: String?
        let latitude: Double?
        let longitude: Double?
    }

    func insertPin(
        id: UUID,
        pinType: String,
        icon: String?,
        color: String?,
        location: String?,
        latitude: Double,
        longitude: Double,
        createdBy: UUID
    ) async throws {
        let body = PinInsert(
            id: id.uuidString,
            pin_type: pinType,
            icon: icon,
            location: location,
            latitude: latitude,
            longitude: longitude,
            color: color,
            created_by: createdBy.uuidString
        )
        _ = try await supabase
            .database
            .schema("api")
            .from("pins")
            .insert(body)
            .execute()
    }

    func updatePin(
        id: UUID,
        icon: String? = nil,
        color: String? = nil,
        location: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil
    ) async throws {
        let update = PinUpdate(
            icon: icon,
            color: color,
            location: location,
            latitude: latitude,
            longitude: longitude
        )
        _ = try await supabase
            .database
            .schema("api")
            .from("pins")
            .update(update)
            .eq("id", value: id.uuidString)
            .execute()
    }
}


