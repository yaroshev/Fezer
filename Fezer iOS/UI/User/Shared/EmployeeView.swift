import SwiftUI

struct EmployeeView: View {
    let user: User
    @StateObject private var authManager = AuthManager.shared
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Home Tab
            HomeView(user: user, selectedTab: $selectedTab)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)
            
            // Tools Tab (replaced Employee)
            NavigationView {
                ToolScannerView(user: user)
            }
            .tabItem {
                Label("Tools", systemImage: "qrcode")
            }
            .tag(1)
            
            // Settings Tab
            SettingsView(user: user)
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(2)
            
            // Profile Tab
            ProfileView(user: user)
                .tabItem {
                    Label("Profile", systemImage: "person.fill")
                }
                .tag(3)
        }
        .onAppear {
            UITabBar.appearance().backgroundColor = UIColor.systemBackground
        }
        .toolbar(.visible, for: .tabBar)
    }
}

struct EmployeeView_Previews: PreviewProvider {
    static var previews: some View {
        EmployeeView(user: User(
            id: UUID(),
            email: "employee@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        ))
    }
} 