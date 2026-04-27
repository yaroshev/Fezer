import SwiftUI
import Supabase
import AuthenticationServices

@MainActor
class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published var currentUser: User?
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var error: AuthError?
    @Published var isRestoringSession = true
    @Published var isOAuthPending = false
    @Published var pendingReactivation: User?
    
    private let supabase = SupabaseService.shared
    
    private init() {
        Task {
            await restoreSession()
        }
    }
    
    func restoreSession() async {
        debugLog("AuthManager: Attempting to restore session...")
        
        isRestoringSession = true
        error = nil
        
        do {
            if let session = try await supabase.getCurrentSession() {
                debugLog("AuthManager: Found existing session, attempting to restore user data...")
                
                let userId = session.user.id.uuidString
                debugLog("AuthManager: Session user ID: \(userId)")
                
                // Check if restoration was cancelled
                guard !Task.isCancelled else {
                    debugLog("AuthManager: Session restoration was cancelled")
                    await clearAuthState()
                    isRestoringSession = false
                    return
                }
                
                do {
                    let user = try await supabase.fetchUserById(userId: userId)
                    
                    guard !Task.isCancelled else {
                        debugLog("AuthManager: Session restoration was cancelled after user fetch")
                        await clearAuthState()
                        isRestoringSession = false
                        return
                    }
                    
                    if user.deactivatedAt != nil {
                        debugLog("AuthManager: User is deactivated, prompting for reactivation")
                        pendingReactivation = user
                    } else {
                        currentUser = user
                        isAuthenticated = true
                        GamificationManager.shared.setAuthenticatedUser(user.id)
                        PermissionEngine.shared.load()
                        onAuthenticated(user: user)
                        debugLog("AuthManager: Session restored successfully for user: \(user.email)")
                    }
                } catch {
                    debugLog("AuthManager: api.users record missing, attempting ensure_user_self RPC")
                    do {
                        try await supabase.ensureUserRowExists()
                        let user = try await supabase.fetchUserById(userId: userId)
                        if user.deactivatedAt != nil {
                            debugLog("AuthManager: User is deactivated after ensure_user_self")
                            pendingReactivation = user
                        } else {
                            currentUser = user
                            isAuthenticated = true
                            GamificationManager.shared.setAuthenticatedUser(user.id)
                            PermissionEngine.shared.load()
                            onAuthenticated(user: user)
                            debugLog("AuthManager: Session restored after ensure_user_self for user: \(user.email)")
                        }
                    } catch {
                        debugLog("AuthManager: Failed to restore after ensure_user_self: \(error)")
                        await clearAuthState()
                    }
                }
            } else {
                debugLog("AuthManager: No existing session found")
                await clearAuthState()
            }
        } catch {
            // Handle cancellation gracefully
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                debugLog("AuthManager: Session restoration was cancelled")
                await clearAuthState()
            } else {
                debugLog("AuthManager: Session restoration failed: \(error)")
                await clearAuthState()
            }
        }
        
        isRestoringSession = false
        debugLog("AuthManager: Session restoration completed, isAuthenticated: \(isAuthenticated)")
    }
    
    private func clearAuthState() async {
        ProfileContextStore.shared.prepareForLogout()
        currentUser = nil
        isAuthenticated = false
        error = nil
        UserConnectionService.shared.clearSession()
        PermissionEngine.shared.reset()
        ToolAccessNotificationService.shared.stopListening()
        TaskRealtimeService.shared.stopListening()
        NoteRealtimeService.shared.stopListening()
    }

    private func onAuthenticated(user: User) {
        ProfileContextStore.shared.resetForNewSession()
        ToolAccessNotificationService.shared.startListening(userId: user.id)
        TaskRealtimeService.shared.startListening(userId: user.id)
        NoteRealtimeService.shared.startListening(userId: user.id)
        PushTokenSyncService.shared.registerForRemoteNotifications()
        TaskWorkSessionStore.shared.publishFromDisk()
    }
    
    func signIn(email: String, password: String) async {
        debugLog("AuthManager: Starting sign-in for \(email)")
        isLoading = true
        error = nil
        
        do {
            debugLog("AuthManager: Calling SupabaseService.signIn")
            let user = try await supabase.signIn(email: email, password: password)
            debugLog("AuthManager: Successfully signed in user with role: \(user.role)")
            if user.deactivatedAt != nil {
                debugLog("AuthManager: User account is deactivated, prompting reactivation")
                pendingReactivation = user
            } else {
                currentUser = user
                isAuthenticated = true
                GamificationManager.shared.setAuthenticatedUser(user.id)
                PermissionEngine.shared.load()
                onAuthenticated(user: user)
            }
        } catch let error as AuthError {
            debugLog("AuthManager: Auth error during sign-in: \(error)")
            self.error = error
            currentUser = nil
            isAuthenticated = false
        } catch {
            debugLog("AuthManager: Unknown error during sign-in: \(error)")
            self.error = .invalidCredentials
            currentUser = nil
            isAuthenticated = false
        }
        
        isLoading = false
        debugLog("AuthManager: Sign-in process completed, isAuthenticated: \(isAuthenticated)")
    }
    
    func signOut() async {
        isLoading = true
        error = nil
        
        do {
            await PushTokenSyncService.shared.clearDeviceTokenFromAuth()
            PushTokenSyncService.shared.unregisterFromRemoteNotifications()
            try await supabase.signOut()
            TaskWorkSessionStore.shared.clearAllPersistedWorkSessionState()
            await clearAuthState()
            debugLog("AuthManager: Successfully signed out")
        } catch {
            debugLog("AuthManager: Sign out error: \(error)")
            self.error = .invalidSession
        }
        
        isLoading = false
    }
    
    // MARK: - Account Deactivation (soft-delete with 30-day recovery)
    
    func deactivateAccount() async -> Bool {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            try await supabase.requestAccountDeactivation()
            debugLog("AuthManager: Account deactivation succeeded")
            return true
        } catch let authErr as AuthError {
            debugLog("AuthManager: Account deactivation failed: \(authErr)")
            self.error = authErr
            return false
        } catch {
            debugLog("AuthManager: Account deactivation failed: \(error)")
            self.error = .networkError
            return false
        }
    }
    
    func reactivateAccount() async {
        guard let user = pendingReactivation else { return }
        isLoading = true
        error = nil
        do {
            try await supabase.requestAccountReactivation(userId: user.id.uuidString)
            let refreshedUser = try await supabase.fetchUserById(userId: user.id.uuidString)
            currentUser = refreshedUser
            isAuthenticated = true
            pendingReactivation = nil
            GamificationManager.shared.setAuthenticatedUser(refreshedUser.id)
            PermissionEngine.shared.load()
            onAuthenticated(user: refreshedUser)
            debugLog("AuthManager: Account reactivated for \(refreshedUser.email)")
        } catch {
            debugLog("AuthManager: Account reactivation failed: \(error)")
            self.error = .networkError
        }
        isLoading = false
    }
    
    func cancelReactivation() async {
        pendingReactivation = nil
        await signOut()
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
                        emergencyContacts: [],
                        dateOfBirth: nil,
                        bio: nil,
                        department: nil,
                        position: nil,
                        companyName: nil,
                        startDate: nil
                    )
                } catch {
                    // Non-fatal: profile update can be completed later after confirmation
                    debugLog("AuthManager: Profile update post-signup failed: \(error)")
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
            debugLog("AuthManager: Initiating Google OAuth sign-in")
            try await supabase.signInWithGoogle()
            // Watchdog to avoid indefinite hang if callback not received
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 20 * 1_000_000_000)
                await MainActor.run {
                    guard let self = self else { return }
                    if self.isOAuthPending && !self.isAuthenticated {
                        debugLog("AuthManager: OAuth callback not received within timeout")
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
    
    /// OAuth flow (web) - no native user info. Use when user declines to share profile.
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
                        debugLog("AuthManager: Apple OAuth callback not received within timeout")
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

    /// Native Sign in with Apple. Requests name and email, then syncs to profile if user consented.
    func signInWithAppleNative(shareProfile: Bool) async {
        isLoading = true
        error = nil
        do {
            let scopes: [ASAuthorization.Scope] = shareProfile ? [.fullName, .email] : []
            let credential = try await AppleSignInCoordinator().performSignIn(requestedScopes: scopes)

            guard let idToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
                error = .networkError
                isLoading = false
                return
            }

            let (session, appleProfile) = try await supabase.signInWithAppleIdToken(
                idToken: idToken,
                fullName: shareProfile ? credential.fullName : nil,
                email: shareProfile ? credential.email : nil
            )

            try await supabase.ensureUserRowExists()

            let userId = session.user.id.uuidString
            let user = try await supabase.fetchUserById(userId: userId)

            if user.deactivatedAt != nil {
                pendingReactivation = user
            } else {
                currentUser = user
                isAuthenticated = true
                GamificationManager.shared.setAuthenticatedUser(user.id)
                PermissionEngine.shared.load()
                onAuthenticated(user: user)

                if let profile = appleProfile, (profile.firstName != nil || profile.lastName != nil) {
                    do {
                        try await ProfileService.shared.updateProfile(
                            userId: user.id,
                            firstName: profile.firstName,
                            lastName: profile.lastName,
                            phoneNumber: nil,
                            emergencyContacts: user.emergencyContacts,
                            dateOfBirth: nil,
                            bio: nil,
                            department: nil,
                            position: nil,
                            companyName: nil,
                            startDate: nil
                        )
                        currentUser = try await supabase.fetchUserById(userId: userId)
                        ProfileContextStore.shared.resetForNewSession()
                        debugLog("AuthManager: Apple profile synced for \(user.email)")
                    } catch {
                        debugLog("AuthManager: Profile sync after Apple sign-in failed: \(error)")
                    }
                }
            }
        } catch AppleSignInError.userCanceled {
            error = nil
        } catch is AppleSignInError {
            self.error = .networkError
        } catch {
            self.error = .networkError
        }
        isLoading = false
    }

    func refreshSession() async {
        debugLog("AuthManager: Manually refreshing session...")
        
        // Prevent overlapping refresh operations
        guard !isRestoringSession else {
            debugLog("AuthManager: Session refresh skipped - restoration already in progress")
            return
        }
        
        await restoreSession()
    }
    
    /// Updates the current user (e.g. after profile edit). Use when profile changes are saved so the app reflects them without restart.
    func updateCurrentUser(_ user: User) {
        guard currentUser?.id == user.id else { return }
        currentUser = user
    }
    
    // MARK: - OAuth completion (single, linear flow to avoid races)
    func completeOAuthLogin(from url: URL) async {
        debugLog("AuthManager: completeOAuthLogin called with URL: \(url.absoluteString)")
        isLoading = true
        error = nil
        do {
            // 1) Finish OAuth and establish session
            try await supabase.supabaseClient.auth.session(from: url)
            debugLog("AuthManager: OAuth session established from callback URL")
            // 2) Ensure api.users row exists
            do {
                try await supabase.ensureUserRowExists()
                debugLog("AuthManager: ensure_user_self executed after OAuth")
            } catch {
                debugLog("AuthManager: ensure_user_self failed after OAuth: \(error)")
            }
            // 3) Load current session and user
            if let session = try await supabase.getCurrentSession() {
                let userId = session.user.id.uuidString
                let user = try await supabase.fetchUserById(userId: userId)
                if user.deactivatedAt != nil {
                    pendingReactivation = user
                    debugLog("AuthManager: OAuth user is deactivated, prompting reactivation")
                } else {
                    currentUser = user
                    isAuthenticated = true
                    GamificationManager.shared.setAuthenticatedUser(user.id)
                    PermissionEngine.shared.load()
                    onAuthenticated(user: user)
                    debugLog("AuthManager: OAuth login completed for user: \(user.email)")
                }
            } else {
                debugLog("AuthManager: No session after OAuth callback")
                await clearAuthState()
            }
        } catch {
            debugLog("AuthManager: OAuth completion error: \(error)")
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
                    debugLog("AuthManager: Session detected via polling (attempt \(attempt))")
                    // Ensure api.users row exists
                    do { try await supabase.ensureUserRowExists() } catch {
                        debugLog("AuthManager: ensure_user_self failed in polling path: \(error)")
                    }
                    let userId = session.user.id.uuidString
                    let user = try await supabase.fetchUserById(userId: userId)
                    await MainActor.run {
                        if user.deactivatedAt != nil {
                            self.pendingReactivation = user
                            self.isOAuthPending = false
                            self.isLoading = false
                            debugLog("AuthManager: OAuth polling detected deactivated user")
                        } else {
                            self.currentUser = user
                            self.isAuthenticated = true
                            self.isOAuthPending = false
                            self.isLoading = false
                            GamificationManager.shared.setAuthenticatedUser(user.id)
                            PermissionEngine.shared.load()
                            self.onAuthenticated(user: user)
                            debugLog("AuthManager: OAuth login completed via polling for user: \(user.email)")
                        }
                    }
                    return
                }
            } catch {
                // ignore and continue
            }
            try? await Task.sleep(nanoseconds: 500 * 1_000_000)
        }
        debugLog("AuthManager: Session not found after polling window")
    }
    
    @ViewBuilder
    func routeToUserView() -> some View {
        if let user = currentUser {
            switch user.role {
            case .developer:
                DeveloperView(user: user)
            case .user:
                UserTabView(user: user)
                    .environmentObject(ProfileContextStore.shared)
            }
        } else {
            Text("Error: No user found")
                .foregroundColor(.red)
        }
    }
} 

