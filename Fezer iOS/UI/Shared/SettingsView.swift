import SwiftUI

struct SettingsView: View {
    let user: User
    @StateObject private var authManager = AuthManager.shared
    @State private var showDeactivateConfirm = false
    @State private var showDeactivateFinalConfirm = false
    @State private var showDeactivateSuccess = false
    @State private var showDeactivateError = false
    @State private var deactivateErrorMessage: String?
    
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
                
                Section(header:
                            Text("Security")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                ) {
                    NavigationLink("Change Password") { ChangePasswordView(userEmail: user.email) }
                    
                    Button("Sign Out") {
                        Task { await authManager.signOut() }
                    }
                    .foregroundColor(.red)
                }

                Section(header:
                            Text("Storage")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                ) {
                    NavigationLink {
                        StorageInspectorView()
                    } label: {
                        Label("View App Storage", systemImage: "internaldrive")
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
                    
                    Link("Privacy Policy", destination: URL(string: "https://fezer.app/privacypolicy")!)
                }
                
                Section {
                    Button {
                        showDeactivateConfirm = true
                    } label: {
                        Text("Delete Account")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.red)
                    .foregroundColor(.white)
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("Settings")
            .alert("Delete your account?", isPresented: $showDeactivateConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Continue", role: .destructive) { showDeactivateFinalConfirm = true }
            } message: {
                Text("Your account will be deactivated. You have 30 days to sign back in and recover it. After that, your data will be permanently deleted.")
            }
            .alert("Are you sure?", isPresented: $showDeactivateFinalConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Delete Account", role: .destructive) {
                    Task {
                        let success = await authManager.deactivateAccount()
                        if success {
                            showDeactivateSuccess = true
                        } else {
                            deactivateErrorMessage = authManager.error?.errorDescription ?? "Failed to deactivate your account. Please try again."
                            showDeactivateError = true
                        }
                    }
                }
            } message: {
                Text("You can recover your account by signing back in within 30 days.")
            }
            .alert("Account deleted", isPresented: $showDeactivateSuccess) {
                Button("OK") {
                    Task { await authManager.signOut() }
                }
            } message: {
                Text("Your account has been deactivated. Sign back in within 30 days to recover it.")
            }
            .alert("Something went wrong", isPresented: $showDeactivateError) {
                Button("OK") {
                    showDeactivateError = false
                    deactivateErrorMessage = nil
                }
            } message: {
                Text(deactivateErrorMessage ?? "Failed to deactivate your account. Please try again.")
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
