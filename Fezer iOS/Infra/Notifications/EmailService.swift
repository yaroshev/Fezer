import Combine
import Foundation
import Supabase

/// Minimal email-related helpers used by auth flows.
final class EmailService: ObservableObject {
    static let shared = EmailService()

    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    /// Supabase sends the password reset message via configured auth templates.
    func sendPasswordResetEmail(to email: String) async throws {
        try await supabase.auth.resetPasswordForEmail(email)
    }
}
