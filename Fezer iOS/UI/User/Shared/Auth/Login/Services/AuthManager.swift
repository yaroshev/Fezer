import SwiftUI
import Supabase

@MainActor
class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var currentUser: User?
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var error: AuthError?
    @Published var isRestoringSession = true
    @Published var isOAuthPending = false
    
    private let supabase = SupabaseService.shared
    
    private init() {
        Task {
            await restoreSession()
        }
    }
    
    func restoreSession() async {
        print("AuthManager: Attempting to restore session...")
        
        isRestoringSession = true
        error = nil
        
        do {
            if let session = try await supabase.getCurrentSession() {
                print("AuthManager: Found existing session, attempting to restore user data...")
                
                let userId = session.user.id.uuidString
                print("AuthManager: Session user ID: \(userId)")
                
                // Check if restoration was cancelled
                guard !Task.isCancelled else {
                    print("AuthManager: Session restoration was cancelled")
                    await clearAuthState()
                    isRestoringSession = false
                    return
                }
                
                do {
                    let user = try await supabase.fetchUserById(userId: userId)
                    
                    // Check again before updating state
                    guard !Task.isCancelled else {
                        print("AuthManager: Session restoration was cancelled after user fetch")
                        await clearAuthState()
                        isRestoringSession = false
                        return
                    }
                    
                    currentUser = user
                    isAuthenticated = true
                    GamificationManager.shared.setAuthenticatedUser(user.id)
                    print("AuthManager: Session restored successfully for user: \(user.email)")
                } catch {
                    print("AuthManager: api.users record missing, attempting ensure_user_self RPC")
                    do {
                        try await supabase.ensureUserRowExists()
                        let user = try await supabase.fetchUserById(userId: userId)
                        currentUser = user
                        isAuthenticated = true
                        GamificationManager.shared.setAuthenticatedUser(user.id)
                        print("AuthManager: Session restored after ensure_user_self for user: \(user.email)")
                    } catch {
                        print("AuthManager: Failed to restore after ensure_user_self: \(error)")
                        await clearAuthState()
                    }
                }
            } else {
                print("AuthManager: No existing session found")
                await clearAuthState()
            }
        } catch {
            // Handle cancellation gracefully
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                print("AuthManager: Session restoration was cancelled")
                await clearAuthState()
            } else {
                print("AuthManager: Session restoration failed: \(error)")
                await clearAuthState()
            }
        }
        
        isRestoringSession = false
        print("AuthManager: Session restoration completed, isAuthenticated: \(isAuthenticated)")
    }
    
    private func clearAuthState() async {
        currentUser = nil
        isAuthenticated = false
        error = nil
    }
    
    func signIn(email: String, password: String) async {
        print("AuthManager: Starting sign-in for \(email)")
        isLoading = true
        error = nil
        
        do {
            print("AuthManager: Calling SupabaseService.signIn")
            let user = try await supabase.signIn(email: email, password: password)
            print("AuthManager: Successfully signed in user with role: \(user.role)")
            currentUser = user
            isAuthenticated = true
            GamificationManager.shared.setAuthenticatedUser(user.id)
        } catch let error as AuthError {
            print("AuthManager: Auth error during sign-in: \(error)")
            self.error = error
            currentUser = nil
            isAuthenticated = false
        } catch {
            print("AuthManager: Unknown error during sign-in: \(error)")
            self.error = .invalidCredentials
            currentUser = nil
            isAuthenticated = false
        }
        
        isLoading = false
        print("AuthManager: Sign-in process completed, isAuthenticated: \(isAuthenticated)")
    }
    
    func signOut() async {
        isLoading = true
        error = nil
        
        do {
            try await supabase.signOut()
            await clearAuthState()
            print("AuthManager: Successfully signed out")
        } catch {
            print("AuthManager: Sign out error: \(error)")
            self.error = .invalidSession
        }
        
        isLoading = false
    }
    
    // MARK: - Account Deletion
    /// Requests server-side account deletion for the current user.
    /// Returns true on success. Caller is responsible for signing out and showing messages.
    func deleteAccount() async -> Bool {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            try await SupabaseService.shared.requestAccountDeletion()
            print("AuthManager: Account deletion request succeeded")
            return true
        } catch {
            print("AuthManager: Account deletion failed: \(error)")
            self.error = .networkError
            return false
        }
    }
    
    // MARK: - Sign Up (email/password + optional profile)
    func signUp(
        email: String,
        password: String,
        firstName: String? = nil,
        lastName: String? = nil,
        phoneNumber: String? = nil
    ) async {
        isLoading = true
        error = nil
        do {
            let session = try await supabase.signUp(email: email, password: password)
            // If immediate session exists (no email confirmation required), try updating basic profile
            if let session = session {
                let userId = session.user.id
                do {
                    try await ProfileService.shared.updateProfile(
                        userId: userId,
                        firstName: firstName?.trimmedIfNotEmpty,
                        lastName: lastName?.trimmedIfNotEmpty,
                        phoneNumber: phoneNumber?.trimmedIfNotEmpty,
                        dateOfBirth: nil,
                        bio: nil,
                        department: nil,
                        position: nil,
                        companyName: nil,
                        startDate: nil
                    )
                } catch {
                    // Non-fatal: profile update can be completed later after confirmation
                    print("AuthManager: Profile update post-signup failed: \(error)")
                }
            }
            // After sign-up, restore session and user profile (handles email confirmation flow)
            await restoreSession()
        } catch let error as AuthError {
            self.error = error
        } catch {
            self.error = .invalidCredentials
        }
        isLoading = false
    }

    // MARK: - OAuth
    func signInWithGoogle() async {
        isLoading = true
        isOAuthPending = true
        error = nil
        do {
            print("AuthManager: Initiating Google OAuth sign-in")
            try await supabase.signInWithGoogle()
            // Watchdog to avoid indefinite hang if callback not received
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 20 * 1_000_000_000)
                await MainActor.run {
                    guard let self = self else { return }
                    if self.isOAuthPending && !self.isAuthenticated {
                        print("AuthManager: OAuth callback not received within timeout")
                        self.isOAuthPending = false
                        self.isLoading = false
                        self.error = .networkError
                    }
                }
            }
            // Fallback: poll for session in case callback delivery fails
            Task { [weak self] in
                guard let self else { return }
                await self.pollForSessionAndCompleteAuth()
            }
        } catch {
            self.error = .networkError
            isOAuthPending = false
            isLoading = false
        }
    }
    
    func signInWithApple() async {
        isLoading = true
        isOAuthPending = true
        error = nil
        do {
            try await supabase.signInWithApple()
            // Watchdog to avoid indefinite hang if callback not received
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 20 * 1_000_000_000)
                await MainActor.run {
                    guard let self = self else { return }
                    if self.isOAuthPending && !self.isAuthenticated {
                        print("AuthManager: Apple OAuth callback not received within timeout")
                        self.isOAuthPending = false
                        self.isLoading = false
                        self.error = .networkError
                    }
                }
            }
            // Fallback: poll for session in case callback delivery fails
            Task { [weak self] in
                guard let self else { return }
                await self.pollForSessionAndCompleteAuth()
            }
        } catch {
            self.error = .networkError
            isOAuthPending = false
            isLoading = false
        }
    }

    func refreshSession() async {
        print("AuthManager: Manually refreshing session...")
        
        // Prevent overlapping refresh operations
        guard !isRestoringSession else {
            print("AuthManager: Session refresh skipped - restoration already in progress")
            return
        }
        
        await restoreSession()
    }
    
    // MARK: - OAuth completion (single, linear flow to avoid races)
    func completeOAuthLogin(from url: URL) async {
        print("AuthManager: completeOAuthLogin called with URL: \(url.absoluteString)")
        isLoading = true
        error = nil
        do {
            // 1) Finish OAuth and establish session
            try await supabase.supabaseClient.auth.session(from: url)
            print("AuthManager: OAuth session established from callback URL")
            // 2) Ensure api.users row exists
            do {
                try await supabase.ensureUserRowExists()
                print("AuthManager: ensure_user_self executed after OAuth")
            } catch {
                print("AuthManager: ensure_user_self failed after OAuth: \(error)")
            }
            // 3) Load current session and user
            if let session = try await supabase.getCurrentSession() {
                let userId = session.user.id.uuidString
                let user = try await supabase.fetchUserById(userId: userId)
                currentUser = user
                isAuthenticated = true
                GamificationManager.shared.setAuthenticatedUser(user.id)
                print("AuthManager: OAuth login completed for user: \(user.email)")
            } else {
                print("AuthManager: No session after OAuth callback")
                await clearAuthState()
            }
        } catch {
            print("AuthManager: OAuth completion error: \(error)")
            self.error = .networkError
            await clearAuthState()
        }
        isOAuthPending = false
        isLoading = false
    }

    // MARK: - Fallback session polling when callback delivery fails
    private func pollForSessionAndCompleteAuth() async {
        // Poll up to ~10s
        for attempt in 1...20 {
            do {
                if let session = try await supabase.getCurrentSession() {
                    print("AuthManager: Session detected via polling (attempt \(attempt))")
                    // Ensure api.users row exists
                    do { try await supabase.ensureUserRowExists() } catch {
                        print("AuthManager: ensure_user_self failed in polling path: \(error)")
                    }
                    let userId = session.user.id.uuidString
                    let user = try await supabase.fetchUserById(userId: userId)
                    await MainActor.run {
                        self.currentUser = user
                        self.isAuthenticated = true
                        self.isOAuthPending = false
                        self.isLoading = false
                        GamificationManager.shared.setAuthenticatedUser(user.id)
                        print("AuthManager: OAuth login completed via polling for user: \(user.email)")
                    }
                    return
                }
            } catch {
                // ignore and continue
            }
            try? await Task.sleep(nanoseconds: 500 * 1_000_000)
        }
        print("AuthManager: Session not found after polling window")
    }
    
    @ViewBuilder
    func routeToUserView() -> some View {
        if let user = currentUser {
            switch user.role {
            case .developer:
                DeveloperView(user: user)
            case .user:
                UserTabView(user: user)
            }
        } else {
            Text("Error: No user found")
                .foregroundColor(.red)
        }
    }
} 

