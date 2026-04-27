import Foundation
import Supabase
import AuthenticationServices

class SupabaseService {
    static let shared = SupabaseService()

    private let client: SupabaseClient
    let supabaseURL: URL
    private let supabaseAnonKey: String

    var supabaseClient: SupabaseClient { client }

    private init() {
        let url = URL(string: "https://bpnwodgubpmhhkpoygip.supabase.co")!
        let supabaseKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDcyNjc4NDgsImV4cCI6MjA2Mjg0Mzg0OH0.5Qobz9DDYdZifml0saDu8aEMgXwTP8sAczotl1JrKpQ"

        self.supabaseURL = url
        self.supabaseAnonKey = supabaseKey
        // Opt in to future default: emit stored session as `.initialSession` before refresh (see supabase-swift #822).
        client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: supabaseKey,
            options: SupabaseClientOptions(
                auth: .init(emitLocalSessionAsInitialSession: true)
            )
        )
    }

    // MARK: - Authentication

    func signUp(email: String, password: String) async throws -> Session? {
        try await client.auth.signUp(email: email, password: password).session
    }

    func signInWithGoogle(redirectURL: URL? = nil) async throws {
        let url = redirectURL ?? defaultRedirectURL()
        _ = try await client.auth.signInWithOAuth(provider: .google, redirectTo: url, queryParams: [("prompt", "select_account")])
    }

    func signInWithApple(redirectURL: URL? = nil) async throws {
        let url = redirectURL ?? defaultRedirectURL()
        _ = try await client.auth.signInWithOAuth(provider: .apple, redirectTo: url)
    }

    func signInWithAppleIdToken(idToken: String, fullName: PersonNameComponents?, email: String?) async throws -> (session: Session, appleProfile: AppleProfileData?) {
        let session = try await client.auth.signInWithIdToken(credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken))
        let profile: AppleProfileData? = {
            guard let fullName else { return nil }
            let first = (fullName.givenName ?? "").trimmingCharacters(in: .whitespaces)
            let last = (fullName.familyName ?? "").trimmingCharacters(in: .whitespaces)
            guard !first.isEmpty || !last.isEmpty else { return nil }
            return AppleProfileData(firstName: first.isEmpty ? nil : first, lastName: last.isEmpty ? nil : last, email: email)
        }()
        return (session, profile)
    }

    func signIn(email: String, password: String) async throws -> User {
        let authResponse = try await client.auth.signIn(email: email, password: password)
        let userId = authResponse.user.id.uuidString
        do {
            return try await fetchUserRole(userId: userId)
        } catch {
            try await ensureUserRowExists()
            return try await fetchUserRole(userId: userId)
        }
    }

    func signOut() async throws { try await client.auth.signOut() }

    // MARK: - User Data

    func fetchUserById(userId: String) async throws -> User {
        try await fetchUserRole(userId: userId)
    }

    func fetchUserByEmail(_ email: String) async throws -> User? {
        let response = try await client.schema("api").from("users")
            .select("id, email, first_name, last_name, role, phone_number, emergency_contacts, avatar_url, date_of_birth, bio, department, position, deactivated_at")
            .eq("email", value: email).limit(1).execute()
        if let users = try? JSONDecoder().decode([UserResponseWithNames].self, from: response.data), let first = users.first {
            return decodeUser(from: first)
        }
        if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]], let first = arr.first,
           let id = first["id"] as? String, let emailVal = first["email"] as? String, let role = first["role"] as? String {
            return User(id: UUID(uuidString: id) ?? UUID(), email: emailVal,
                        firstName: first["first_name"] as? String, lastName: first["last_name"] as? String,
                        role: User.UserRole(rawValue: role) ?? .user, phoneNumber: first["phone_number"] as? String,
                        avatarUrl: first["avatar_url"] as? String, dateOfBirth: nil,
                        bio: first["bio"] as? String, department: first["department"] as? String, position: first["position"] as? String)
        }
        return nil
    }

    private func fetchUserRole(userId: String) async throws -> User {
        let response = try await client.schema("api").from("users")
            .select("id, email, first_name, last_name, role, phone_number, emergency_contacts, avatar_url, date_of_birth, bio, department, position, deactivated_at")
            .eq("id", value: userId).single().execute()
        if let row = try? JSONDecoder().decode(UserResponseWithNames.self, from: response.data) {
            return decodeUser(from: row)
        }
        if let dict = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any],
           let id = dict["id"] as? String, let email = dict["email"] as? String, let role = dict["role"] as? String {
            return User(id: UUID(uuidString: id) ?? UUID(), email: email,
                        firstName: dict["first_name"] as? String, lastName: dict["last_name"] as? String,
                        role: User.UserRole(rawValue: role) ?? .user)
        }
        throw AuthError.userNotFound
    }

    private func decodeUser(from r: UserResponseWithNames) -> User {
        let dob = r.date_of_birth.flatMap { Formatters.dateOnly.date(from: $0) }
        let deactivated = r.deactivated_at.flatMap { Formatters.parseISO8601Optional($0) }
        return User(id: UUID(uuidString: r.id) ?? UUID(), email: r.email,
                    firstName: r.first_name, lastName: r.last_name,
                    role: User.UserRole(rawValue: r.role) ?? .user, phoneNumber: r.phone_number,
                    emergencyContacts: r.emergency_contacts ?? [],
                    avatarUrl: r.avatar_url, dateOfBirth: dob, bio: r.bio,
                    department: r.department, position: r.position, deactivatedAt: deactivated)
    }

    // MARK: - Ensure User Record

    func ensureUserRowExists() async throws {
        _ = try await client.schema("api").rpc("ensure_user_self").execute()
    }

    // MARK: - Session

    func getCurrentSession() async throws -> Session? { try await client.auth.session }
    func refreshSession() async throws { try await client.auth.refreshSession() }
    func hasValidSession() async -> Bool { (try? await getCurrentSession()) != nil }

    // MARK: - Account Lifecycle

    func requestAccountDeactivation() async throws {
        guard let session = try await getCurrentSession() else { throw AuthError.invalidSession }
        _ = try await client.schema("api").rpc("deactivate_user", params: ["uid": session.user.id.uuidString]).execute()
    }

    func requestAccountReactivation(userId: String) async throws {
        _ = try await client.schema("api").rpc("reactivate_user", params: ["uid": userId]).execute()
    }

    // MARK: - Password

    func changePassword(email: String, oldPassword: String, newPassword: String) async throws {
        let authResponse = try await client.auth.signIn(email: email, password: oldPassword)
        let userId = authResponse.user.id.uuidString.lowercased()

        guard let session = try? await client.auth.session else { throw AuthError.invalidSession }
        let functionURL = supabaseURL.appendingPathComponent("functions/v1/setup-password")

        var request = URLRequest(url: functionURL)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(supabaseAnonKey)", forHTTPHeaderField: "Authorization")

        var body: [String: Any] = ["password": newPassword, "access_token": session.accessToken, "refresh_token": session.refreshToken]
        if !userId.isEmpty { body["user_id"] = userId }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw AuthError.networkError }
    }

    // MARK: - Helpers

    private func defaultRedirectURL() -> URL {
        if let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
           let schemes = urlTypes.first?["CFBundleURLSchemes"] as? [String], let scheme = schemes.first {
            return URL(string: "\(scheme)://auth-callback")!
        }
        return URL(string: "me.fezer://auth-callback")!
    }
}

// MARK: - Errors

enum AuthError: LocalizedError {
    case invalidSession, userNotFound, invalidCredentials, networkError

    var errorDescription: String? {
        switch self {
        case .invalidSession: return "Invalid session. Please sign in again."
        case .userNotFound: return "User not found."
        case .invalidCredentials: return "Invalid email or password."
        case .networkError: return "Network error. Check your connection."
        }
    }
}

struct AppleProfileData {
    let firstName, lastName, email: String?
}

struct UserResponseWithNames: Codable {
    let id, email: String
    let first_name, last_name: String?
    let role: String
    let phone_number, avatar_url, date_of_birth, bio, department, position, deactivated_at: String?
    let emergency_contacts: [UserEmergencyContact]?
}
