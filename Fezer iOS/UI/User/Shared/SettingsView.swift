import SwiftUI

struct SettingsView: View {
    let user: User
    @StateObject private var authManager = AuthManager.shared
    @State private var notificationsEnabled = true
    @State private var darkModeEnabled = false
    @State private var biometricLoginEnabled = true
    @State private var dataUsageEnabled = false
    
    var body: some View {
        NavigationView {
            List {
                Text("Account")
                    .font(.headline)
                    .foregroundStyle(.secondary)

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

                Text("Preferences")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top)

                Toggle("Notifications", isOn: $notificationsEnabled)
                Toggle("Dark Mode", isOn: $darkModeEnabled)
                Toggle("Biometric Login", isOn: $biometricLoginEnabled)
                Toggle("Data Usage", isOn: $dataUsageEnabled)

                Text("Security")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top)

                Button("Change Password") {
                    // Change password action
                }

                Button("Sign Out") {
                    Task { await authManager.signOut() }
                }
                .foregroundColor(.red)

                Text("About")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top)

                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0.0")
                        .foregroundColor(.secondary)
                }

                Button("Take Welcome Tour") {
                    NotificationCenter.default.post(name: NotificationNames.startWelcomeTour, object: nil)
                }

                Button("Terms of Service") { }
                Button("Privacy Policy") { }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("Settings")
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