import Foundation
import Supabase

final class PhoneNumberService {
    static let shared = PhoneNumberService()
    private let supabase = SupabaseService.shared.supabaseClient
    private init() {}

    func getUserPhoneNumber(userId: UUID) async throws -> PhoneNumber? {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("id, phone_number")
            .eq("id", value: userId.uuidString)
            .single()
            .execute()
        guard let userData = try? JSONDecoder().decode(UserPhoneResponse.self, from: response.data) else {
            throw PhoneNumberError.decodingFailed
        }
        guard let raw = userData.phone_number, !raw.isEmpty else { return nil }
        return PhoneNumber(
            id: UUID(),
            userId: userId,
            phoneNumber: raw,
            phoneType: .mobile,
            isPrimary: true
        )
    }

    func set(userId: UUID, phoneNumber: String, phoneType: PhoneType, isPrimary: Bool = true) async throws -> PhoneNumber {
        try await supabase
            .schema("api")
            .from("users")
            .update(PhoneNumberUpdateRequest(phone_number: phoneNumber))
            .eq("id", value: userId.uuidString)
            .execute()
        return PhoneNumber(
            id: UUID(),
            userId: userId,
            phoneNumber: phoneNumber,
            phoneType: phoneType,
            isPrimary: isPrimary
        )
    }

    func deleteUserPhoneNumber(userId: UUID) async throws {
        try await supabase
            .schema("api")
            .from("users")
            .update(PhoneNumberUpdateRequest(phone_number: nil))
            .eq("id", value: userId.uuidString)
            .execute()
    }

    func validatePhoneNumber(_ phoneNumber: String) -> Bool {
        NSPredicate(format: "SELF MATCHES %@", #"^\+?[\d\s\-\(\)]{10,15}$"#).evaluate(with: phoneNumber)
    }
}

struct UserPhoneResponse: Codable { let id: String; let phone_number: String? }
struct PhoneNumberUpdateRequest: Codable { let phone_number: String? }

enum PhoneNumberError: LocalizedError {
    case decodingFailed
    var errorDescription: String? { "Failed to decode phone number data" }
}
