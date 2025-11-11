import SwiftUI

struct SettingsView: View {
    let user: User
    @StateObject private var authManager = AuthManager.shared
    @State private var showDeleteConfirm = false
    @State private var showDeleteFinalConfirm = false
    @State private var showDeleteSuccess = false
	@State private var showPasswordResetSuccess = false
	@State private var passwordResetError: String?
    
    var body: some View {
        NavigationStack {
            List {
                Section(header:
                            Text("Account")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                ) {
                    HStack {
                        Text("Email")
                        Spacer()
                        Text(user.email)
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Role")
                        Spacer()
                        Text(user.role.rawValue.capitalized)
                            .foregroundColor(.secondary)
                    }
                }
                
                // No preferences for now (unused toggles removed)
                
                Section(header:
                            Text("Security")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                ) {
                    Button("Change Password") {
						Task {
							do {
								try await EmailService.shared.sendPasswordResetEmail(to: user.email)
								showPasswordResetSuccess = true
							} catch {
								passwordResetError = error.localizedDescription
							}
						}
                    }
                    
                    Button("Sign Out") {
                        Task { await authManager.signOut() }
                    }
                    .foregroundColor(.red)
                    
                    Button("Delete Account", role: .destructive) {
                        showDeleteConfirm = true
                    }
                    .foregroundColor(.red)
                    .alert("Delete your account?", isPresented: $showDeleteConfirm) {
                        Button("Cancel", role: .cancel) { }
                        Button("Continue", role: .destructive) { showDeleteFinalConfirm = true }
                    } message: {
                        Text("This will permanently delete your account and associated data. This action cannot be undone.")
                    }
                    .alert("Confirm permanent deletion", isPresented: $showDeleteFinalConfirm) {
                        Button("Cancel", role: .cancel) { }
                        Button("Delete Account", role: .destructive) {
                            Task { await authManager.deleteAccount() }
                        }
                    } message: {
                        Text("Type of data deleted may include profile, tasks, chat, and related activity. Deletion will sign you out immediately.")
                    }
                }
                
                Section(header:
                            Text("About")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                ) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    if FeatureFlags.welcomeTourEnabled {
                        Button("Take Welcome Tour") {
                            NotificationCenter.default.post(name: NotificationNames.startWelcomeTour, object: nil)
                        }
                    }
                    Link("Privacy Policy", destination: URL(string: "https://fezer.app/privacypolicy")!)
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("Settings")
            // Alerts anchored at the List level so titles remain outside button containers
			.alert("Password reset email sent", isPresented: $showPasswordResetSuccess) {
				Button("OK", role: .cancel) { }
			} message: {
				Text("We've sent a password reset link to \(user.email). Check your inbox.")
			}
			.alert("Password reset failed", isPresented: .constant(passwordResetError != nil)) {
				Button("OK", role: .cancel) { passwordResetError = nil }
			} message: {
				Text(passwordResetError ?? "Unknown error")
			}
            .alert("Delete your account?", isPresented: $showDeleteConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Continue", role: .destructive) { showDeleteFinalConfirm = true }
            } message: {
                Text("This will permanently delete your account and associated data. This action cannot be undone.")
            }
            .alert("Confirm permanent deletion", isPresented: $showDeleteFinalConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Delete Account", role: .destructive) {
                    Task {
                        let success = await authManager.deleteAccount()
                        if success { showDeleteSuccess = true }
                    }
                }
            } message: {
                Text("Type of data deleted may include profile, tasks, chat, and related activity.")
            }
            .alert("Account deleted", isPresented: $showDeleteSuccess) {
                Button("OK") {
                    Task { await authManager.signOut() }
                }
            } message: {
                Text("Your account has been deleted. You will be signed out.")
            }
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        ))
    }
} 