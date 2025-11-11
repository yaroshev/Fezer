import SwiftUI

struct ClientView: View {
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
            
            // Client Tab
            ClientTabView(user: user)
                .tabItem {
                    Label("Client", systemImage: "person.2.fill")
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

struct ClientTabView: View {
    let user: User
    
    var body: some View {
        NavigationView {
            VStack {
                Text("Client Dashboard")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding()
                
                Image(systemName: "person.2.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                    .padding()
                
                Text("Client-specific content goes here")
                    .font(.title3)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            .navigationTitle("Client")
        }
    }
}

struct ClientView_Previews: PreviewProvider {
    static var previews: some View {
        ClientView(user: User(
            id: UUID(),
            email: "client@example.com",
            firstName: "Jane",
            lastName: "Smith",
            role: .user
        ))
    }
} 