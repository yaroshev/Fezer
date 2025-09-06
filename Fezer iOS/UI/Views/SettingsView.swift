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
                Section(header: Text("Account")) {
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
                
                Section(header: Text("Preferences")) {
                    Toggle("Notifications", isOn: $notificationsEnabled)
                    Toggle("Dark Mode", isOn: $darkModeEnabled)
                    Toggle("Biometric Login", isOn: $biometricLoginEnabled)
                    Toggle("Data Usage", isOn: $dataUsageEnabled)
                }
                
                Section(header: Text("Security")) {
                    Button("Change Password") {
                        // Change password action
                    }
                    
                    Button("Sign Out") {
                        Task {
                            await authManager.signOut()
                        }
                    }
                    .foregroundColor(.red)
                }
                
                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    Button("Terms of Service") {
                        // Open terms of service
                    }
                    
                    Button("Privacy Policy") {
                        // Open privacy policy
                    }
                }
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
            role: .client
        ))
    }
} 