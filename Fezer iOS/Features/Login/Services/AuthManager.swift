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
    
    private let supabase = SupabaseService.shared
    
    private init() {
        Task {
            await restoreSession()
        }
    }
    
    func restoreSession() async {
        print("AuthManager: Attempting to restore session...")
        
        // Prevent multiple concurrent restoration attempts
        guard isRestoringSession else { return }
        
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
                
                print("AuthManager: Session restored successfully for user: \(user.email)")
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
    
    func refreshSession() async {
        print("AuthManager: Manually refreshing session...")
        
        // Prevent overlapping refresh operations
        guard !isRestoringSession else {
            print("AuthManager: Session refresh skipped - restoration already in progress")
            return
        }
        
        await restoreSession()
    }
    
    @ViewBuilder
    func routeToUserView() -> some View {
        if let user = currentUser {
            switch user.role {
            case .admin:
                AdminView(user: user)
            case .developer:
                DeveloperView(user: user)
            case .client:
                ClientView(user: user)
            case .employee:
                EmployeeView(user: user)
            }
        } else {
            Text("Error: No user found")
                .foregroundColor(.red)
        }
    }
} 