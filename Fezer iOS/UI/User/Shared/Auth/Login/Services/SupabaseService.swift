import Foundation
import Supabase
import AuthenticationServices

class SupabaseService {
    static let shared = SupabaseService()
    
    private let client: SupabaseClient
	private let supabaseBaseURL: URL
	private let supabaseAnonKey: String
    
    // Public getter for other services to access the client
    var supabaseClient: SupabaseClient {
        return client
    }
    
    private init() {
        // Supabase configuration - PRODUCTION
        let supabaseURL = URL(string: "https://bpnwodgubpmhhkpoygip.supabase.co")!
        let supabaseKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDcyNjc4NDgsImV4cCI6MjA2Mjg0Mzg0OH0.5Qobz9DDYdZifml0saDu8aEMgXwTP8sAczotl1JrKpQ"
        
        // LOCAL DEVELOPMENT CONFIG (commented out)
        // let supabaseURL = URL(string: "http://127.0.0.1:54321")!
        // let supabaseKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0"
        
		self.supabaseBaseURL = supabaseURL
		self.supabaseAnonKey = supabaseKey
        client = SupabaseClient(
            supabaseURL: supabaseURL,
            supabaseKey: supabaseKey
        )
    }
    
    // MARK: - Authentication
    
    // Minimal email sign-up (credentials path)
    func signUp(email: String, password: String) async throws -> Session? {
        let response = try await client.auth.signUp(email: email, password: password)
        return response.session
    }

    // OAuth sign-in/up with Google
    func signInWithGoogle(redirectURL: URL? = nil) async throws {
        let url = redirectURL ?? defaultRedirectURL()
        print("SupabaseService: Starting Google OAuth, redirectTo=\(url.absoluteString)")
        do {
            _ = try await client.auth.signInWithOAuth(
                provider: .google,
                redirectTo: url,
                queryParams: [("prompt", "select_account")]
            )
            print("SupabaseService: Google OAuth flow returned to app")
        } catch {
            print("SupabaseService: Google OAuth error: \(error)")
            throw error
        }
    }

    // OAuth sign-in/up with Apple (iOS) - web flow, no native user info
    func signInWithApple(redirectURL: URL? = nil) async throws {
        let url = redirectURL ?? defaultRedirectURL()
        print("SupabaseService: Starting Apple OAuth, redirectTo=\(url.absoluteString)")
        do {
            _ = try await client.auth.signInWithOAuth(
                provider: .apple,
                redirectTo: url
            )
            print("SupabaseService: Apple OAuth flow returned to app")
        } catch {
            print("SupabaseService: Apple OAuth error: \(error)")
            throw error
        }
    }

    /// Native Sign in with Apple using ID token. Returns session and optional Apple profile (name, email) for first-time sign-in.
    func signInWithAppleIdToken(
        idToken: String,
        fullName: PersonNameComponents?,
        email: String?
    ) async throws -> (session: Session, appleProfile: AppleProfileData?) {
        print("SupabaseService: Native Apple sign-in with ID token")
        let session = try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(
                provider: .apple,
                idToken: idToken
            )
        )
        let profile: AppleProfileData? = {
            guard let fullName = fullName else { return nil }
            let given = fullName.givenName ?? ""
            let family = fullName.familyName ?? ""
            let first = given.trimmingCharacters(in: .whitespaces)
            let last = family.trimmingCharacters(in: .whitespaces)
            if first.isEmpty && last.isEmpty { return nil }
            return AppleProfileData(firstName: first.isEmpty ? nil : first, lastName: last.isEmpty ? nil : last, email: email)
        }()
        print("SupabaseService: Native Apple sign-in succeeded, profile=\(profile != nil ? "yes" : "no")")
        return (session, profile)
    }

    // MARK: - Helpers
    private func defaultRedirectURL() -> URL {
        // Prefer URL scheme declared in Info.plist (CFBundleURLTypes)
        if let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
           let firstType = urlTypes.first,
           let schemes = firstType["CFBundleURLSchemes"] as? [String],
           let scheme = schemes.first {
            return URL(string: "\(scheme)://auth-callback")!
        }
        // Fallback to known scheme
        let scheme = "me.fezer"
        return URL(string: "\(scheme)://auth-callback")!
    }

    func signIn(email: String, password: String) async throws -> User {
        print("SupabaseService: Attempting to sign in with email: \(email)")
        do {
            let authResponse = try await client.auth.signIn(
                email: email,
                password: password
            )
            
            print("SupabaseService: Auth successful, got user ID: \(authResponse.user.id)")
            // Convert UUID → String
            let userId = authResponse.user.id.uuidString
            
            print("SupabaseService: Fetching user role for ID: \(userId)")
            do {
                let user = try await fetchUserRole(userId: userId)
                print("SupabaseService: Successfully fetched user with role: \(user.role)")
                return user
            } catch {
                // If the api.users row is missing (common right after email confirmation),
                // ensure it exists via RPC then retry once.
                print("SupabaseService: api.users fetch failed after sign-in, attempting ensure_user_self. Error: \(error)")
                do {
                    try await ensureUserRowExists()
                    let user = try await fetchUserRole(userId: userId)
                    print("SupabaseService: Fetched user after ensure_user_self with role: \(user.role)")
                    return user
                } catch {
                    print("SupabaseService: Failed to fetch user after ensure_user_self: \(error)")
                    throw error
                }
            }
        } catch {
            print("SupabaseService: Sign-in error: \(error)")
            throw error
        }
    }
    
    func signOut() async throws {
        try await client.auth.signOut()
    }
    
    // MARK: - User Data
    
    // Public method to fetch user by ID (for session restoration)
    func fetchUserById(userId: String) async throws -> User {
        print("SupabaseService: Fetching user by ID: \(userId)")
        return try await fetchUserRole(userId: userId)
    }
    
    // Look up a user by email (used by participants UI and invite reconciliation)
    func fetchUserByEmail(_ email: String) async throws -> User? {
        print("SupabaseService: Fetching user by email: \(email)")
        let query = client.database
            .schema("api")
            .from("users")
            .select("id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position, deactivated_at")
            .eq("email", value: email)
            .limit(1)
        do {
            let response = try await query.execute()
            // Prefer decoding with names struct
            if let users = try? JSONDecoder().decode([UserResponseWithNames].self, from: response.data), let first = users.first {
                var dateOfBirth: Date?
                if let dobString = first.date_of_birth {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "yyyy-MM-dd"
                    dateOfBirth = formatter.date(from: dobString)
                }
                var deactivatedAt: Date?
                if let raw = first.deactivated_at {
                    let iso = ISO8601DateFormatter()
                    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                    deactivatedAt = iso.date(from: raw)
                    if deactivatedAt == nil {
                        iso.formatOptions = [.withInternetDateTime]
                        deactivatedAt = iso.date(from: raw)
                    }
                }
                return User(
                    id: UUID(uuidString: first.id) ?? UUID(),
                    email: first.email,
                    firstName: first.first_name,
                    lastName: first.last_name,
                    role: User.UserRole(rawValue: first.role) ?? .user,
                    phoneNumber: first.phone_number,
                    avatarUrl: first.avatar_url,
                    dateOfBirth: dateOfBirth,
                    bio: first.bio,
                    department: first.department,
                    position: first.position,
                    deactivatedAt: deactivatedAt
                )
            }
            // Fallback to generic JSON parsing
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]], let first = arr.first,
               let id = first["id"] as? String, let emailVal = first["email"] as? String, let role = first["role"] as? String {
                return User(
                    id: UUID(uuidString: id) ?? UUID(),
                    email: emailVal,
                    firstName: first["first_name"] as? String,
                    lastName: first["last_name"] as? String,
                    role: User.UserRole(rawValue: role) ?? .user,
                    phoneNumber: first["phone_number"] as? String,
                    avatarUrl: first["avatar_url"] as? String,
                    dateOfBirth: nil,
                    bio: first["bio"] as? String,
                    department: first["department"] as? String,
                    position: first["position"] as? String
                )
            }
            return nil
        } catch {
            print("SupabaseService: fetchUserByEmail error: \(error)")
            return nil
        }
    }
    
    private func fetchUserRole(userId: String) async throws -> User {
        print("SupabaseService: Building query for user ID: \(userId)")
        let query = client.database
            .schema("api")
            .from("users")
            .select("id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position, deactivated_at")
            .eq("id", value: userId)
            .single()
        
        do {
            print("SupabaseService: Executing database query")
            let response = try await query.execute()
            print("SupabaseService: Got response with data: \(String(data: response.data, encoding: .utf8) ?? "nil")")
            
            // First try to decode with the new structure including names
            if let userResponse = try? JSONDecoder().decode(UserResponseWithNames.self, from: response.data) {
                var dateOfBirth: Date?
                if let dobString = userResponse.date_of_birth {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "yyyy-MM-dd"
                    dateOfBirth = formatter.date(from: dobString)
                }
                
                var deactivatedAt: Date?
                if let raw = userResponse.deactivated_at {
                    let iso = ISO8601DateFormatter()
                    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                    deactivatedAt = iso.date(from: raw)
                    if deactivatedAt == nil {
                        iso.formatOptions = [.withInternetDateTime]
                        deactivatedAt = iso.date(from: raw)
                    }
                }
                
                let user = User(
                    id: UUID(uuidString: userResponse.id) ?? UUID(),
                    email: userResponse.email,
                    firstName: userResponse.first_name,
                    lastName: userResponse.last_name,
                    role: User.UserRole(rawValue: userResponse.role) ?? .user,
                    phoneNumber: userResponse.phone_number,
                    avatarUrl: userResponse.avatar_url,
                    dateOfBirth: dateOfBirth,
                    bio: userResponse.bio,
                    department: userResponse.department,
                    position: userResponse.position,
                    deactivatedAt: deactivatedAt
                )
                print("SupabaseService: Successfully decoded user with names: \(user.displayName) with role: \(user.role)")
                return user
            }
            // Fallback to old structure without names - create with minimal data
            else if let basicData = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any],
                     let id = basicData["id"] as? String,
                     let email = basicData["email"] as? String,
                     let role = basicData["role"] as? String {
                
                let user = User(
                    id: UUID(uuidString: id) ?? UUID(),
                    email: email,
                    firstName: basicData["first_name"] as? String,
                    lastName: basicData["last_name"] as? String,
                    role: User.UserRole(rawValue: role) ?? .user,
                    phoneNumber: nil,
                    avatarUrl: nil,
                    dateOfBirth: nil,
                    bio: nil,
                    department: nil,
                    position: nil
                )
                print("SupabaseService: Successfully decoded user (legacy): \(user.email) with role: \(user.role)")
                return user
            }
            else {
                if let responseString = String(data: response.data, encoding: .utf8) {
                    print("SupabaseService: Failed to decode User. Raw response: \(responseString)")
                }
                print("SupabaseService: Throwing userNotFound error")
                throw AuthError.userNotFound
            }
        } catch {
            print("SupabaseService: Error in fetchUserRole: \(error)")
            throw error
        }
    }

    // MARK: - Ensure User Record (RPC)
    /// Call server-side RPC to ensure a corresponding row exists in api.users for the current auth user
    func ensureUserRowExists() async throws {
        print("SupabaseService: Ensuring api.users row via RPC ensure_user_self")
        do {
            // The function lives in the `api` schema; specify it explicitly.
            let _ = try await client.database
                .schema("api")
                .rpc("ensure_user_self")
                .execute()
            print("SupabaseService: ensure_user_self executed successfully")
        } catch {
            print("SupabaseService: ensure_user_self RPC failed: \(error)")
            throw error
        }
    }
    
    // MARK: - Session Management
    
    func getCurrentSession() async throws -> Session? {
        return try await client.auth.session
    }
    
    func refreshSession() async throws {
        try await client.auth.refreshSession()
    }
    
    // Check if current session is valid
    func hasValidSession() async -> Bool {
        do {
            let session = try await getCurrentSession()
            return session != nil
        } catch {
            print("SupabaseService: Error checking session validity: \(error)")
            return false
        }
    }

    // MARK: - Account Deactivation (soft-delete with 30-day recovery)
    
    func requestAccountDeactivation() async throws {
        guard let session = try await getCurrentSession() else {
            throw AuthError.invalidSession
        }
        let uid = session.user.id.uuidString
        do {
            let _ = try await client.database
                .schema("api")
                .rpc("deactivate_user", params: ["uid": uid])
                .execute()
            print("SupabaseService: Account deactivated for \(uid)")
        } catch {
            print("SupabaseService: deactivate_user RPC failed: \(error)")
            throw error
        }
    }
    
    func requestAccountReactivation(userId: String) async throws {
        do {
            let _ = try await client.database
                .schema("api")
                .rpc("reactivate_user", params: ["uid": userId])
                .execute()
            print("SupabaseService: Account reactivated for \(userId)")
        } catch {
            print("SupabaseService: reactivate_user RPC failed: \(error)")
            throw error
        }
    }

	// MARK: - Password Change (In-App)
	/// Change password by verifying the current password, then updating to a new one.
	func changePassword(email: String, oldPassword: String, newPassword: String) async throws {
		// 1) Verify old password by re-authenticating
		var userId: String = ""
		do {
			let authResponse = try await client.auth.signIn(email: email, password: oldPassword)
			userId = authResponse.user.id.uuidString.lowercased()
		} catch {
			print("SupabaseService: Old password verification failed: \(error)")
			throw AuthError.invalidCredentials
		}
		
		// 2) Use Edge Function to update password securely with tokens (avoids SDK version mismatches)
		guard let session = try? await client.auth.session else {
			throw AuthError.invalidSession
		}
		let accessToken = session.accessToken
		let refreshToken = session.refreshToken
		
		let functionURL = supabaseBaseURL.appendingPathComponent("functions/v1/setup-password")
		
		var request = URLRequest(url: functionURL)
		request.httpMethod = "POST"
		request.addValue("application/json", forHTTPHeaderField: "Content-Type")
		request.addValue("Bearer \(supabaseAnonKey)", forHTTPHeaderField: "Authorization")
		
		var body: [String: Any] = [
			"password": newPassword,
			"access_token": accessToken,
			"refresh_token": refreshToken
		]
		if !userId.isEmpty {
			body["user_id"] = userId
		}
		request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
		
		let (data, response) = try await URLSession.shared.data(for: request)
		guard let http = response as? HTTPURLResponse else {
			throw AuthError.networkError
		}
		if !(200...299).contains(http.statusCode) {
			let message = String(data: data, encoding: .utf8) ?? "Unknown error"
			print("SupabaseService: setup-password error: \(http.statusCode) \(message)")
			throw AuthError.networkError
		}
		
		print("SupabaseService: Password changed successfully via edge function")
	}
}

// MARK: - Errors

enum AuthError: LocalizedError {
    case invalidSession
    case userNotFound
    case invalidCredentials
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .invalidSession:
            return "Your session is invalid or the user ID format is incorrect. Please sign in again."
        case .userNotFound:
            return "User not found or data couldn't be processed. Please check your credentials."
        case .invalidCredentials:
            return "Invalid email or password."
        case .networkError:
            return "Network error. Please check your connection and try again."
        }
    }
}

// MARK: - Apple Sign In

struct AppleProfileData {
    let firstName: String?
    let lastName: String?
    let email: String?
}

// MARK: - Database Response Models

struct UserResponseWithNames: Codable {
    let id: String
    let email: String
    let first_name: String?
    let last_name: String?
    let role: String
    let phone_number: String?
    let avatar_url: String?
    let date_of_birth: String?
    let bio: String?
    let department: String?
    let position: String?
    let deactivated_at: String?
}
