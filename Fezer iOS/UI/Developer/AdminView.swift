import SwiftUI

struct AdminView: View {
    let user: User
    @StateObject private var authManager = AuthManager.shared
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    @State private var selectedTab = 0
    @State private var pendingRequestCount = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Home Tab
            HomeView(user: user, selectedTab: $selectedTab)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)
            
            // Management Tab
            if pendingRequestCount > 0 {
                AdminTabView(user: user, pendingRequestCount: pendingRequestCount)
                    .tabItem {
                        Label("Management", systemImage: "briefcase.fill")
                    }
                    .badge(pendingRequestCount)
                    .tag(1)
            } else {
                AdminTabView(user: user, pendingRequestCount: pendingRequestCount)
                    .tabItem {
                        Label("Management", systemImage: "briefcase.fill")
                    }
                    .tag(1)
            }
            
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
        .task {
            await loadPendingRequestCount()
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.requestProcessed)) { _ in
            Task {
                await loadPendingRequestCount()
            }
        }
        .toolbar(.visible, for: .tabBar)
    }
    
    private func loadPendingRequestCount() async {
        do {
            let count = try await accessRequestService.getPendingRequestCount()
            await MainActor.run {
                pendingRequestCount = count
            }
        } catch {
            print("AdminView: Error loading pending request count: \(error)")
        }
    }
}

struct AdminTabView: View {
    let user: User
    let pendingRequestCount: Int
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Text("Management Dashboard")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Manage your organization")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)
                    
                    // My Projects Button
                    NavigationLink(destination: MyProjectsView()) {
                        HStack(spacing: 16) {
                            // Icon container
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.blue)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: "building.2")
                                        .foregroundColor(.white)
                                        .font(.system(size: 24, weight: .medium))
                                )
                            
                            // Text content
                            VStack(alignment: .leading, spacing: 4) {
                                Text("My Projects")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                
                                Text("Create and manage work projects")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            // Chevron
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color(UIColor.tertiaryLabel))
                                .font(.system(size: 14, weight: .medium))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(Color(.systemGray6))
                        .cornerRadius(16)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
                    // My Inventory Button
                    NavigationLink(destination: MyInventoryView()) {
                        HStack(spacing: 16) {
                            // Icon container
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.orange)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: "wrench.and.screwdriver")
                                        .foregroundColor(.white)
                                        .font(.system(size: 24, weight: .medium))
                                )
                            
                            // Text content
                            VStack(alignment: .leading, spacing: 4) {
                                Text("My Inventory")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                
                                Text("Manage tools and materials")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            // Chevron
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color(UIColor.tertiaryLabel))
                                .font(.system(size: 14, weight: .medium))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(Color(.systemGray6))
                        .cornerRadius(16)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
					// My Human Resources Button
					NavigationLink(destination: PeopleHubView(currentUser: user)) {
                        ZStack {
                            HStack(spacing: 16) {
                                // Icon container
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.pink)
                                    .frame(width: 50, height: 50)
                                    .overlay(
                                        Image(systemName: "person.3.sequence")
                                            .foregroundColor(.white)
                                            .font(.system(size: 24, weight: .medium))
                                    )
                                
                                // Text content
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("My Human Resources")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)
                                    
                                    Text("Manage teams and people")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                // Chevron
                                Image(systemName: "chevron.right")
                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color(.systemGray6))
                            .cornerRadius(16)
                            
                            // Red dot positioned at top-right corner of entire button
                            if pendingRequestCount > 0 {
                                VStack {
                                    HStack {
                                        Spacer()
                                        Text("\(pendingRequestCount)")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(minWidth: 18, minHeight: 18)
                                            .background(Color.red)
                                            .clipShape(Circle())
                                            .offset(x: -8, y: 8)
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
                    // My Reports Button
                    NavigationLink(destination: MyReportsView()) {
                        HStack(spacing: 16) {
                            // Icon container
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.purple)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: "chart.bar")
                                        .foregroundColor(.white)
                                        .font(.system(size: 24, weight: .medium))
                                )
                            
                            // Text content
                            VStack(alignment: .leading, spacing: 4) {
                                Text("My Reports")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                
                                Text("View progress reports")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            // Chevron
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color(UIColor.tertiaryLabel))
                                .font(.system(size: 14, weight: .medium))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(Color(.systemGray6))
                        .cornerRadius(16)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
                    // Additional admin features section
                    VStack(spacing: 16) {
                        HStack {
                            Text("Management Tools")
                                .font(.title3)
                                .fontWeight(.semibold)
                            
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        
                        // Additional admin features (coming soon)
                        VStack(spacing: 12) {
                            // Reports row moved to main section above
                            AdminFeatureRow(
                                title: "Settings",
                                description: "Configure app settings",
                                icon: "gear",
                                isEnabled: false
                            )
                        }
                        .padding(.horizontal, 20)
                    }
                    
                    Spacer(minLength: 40)
                }
            }
            .navigationTitle("Management")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Admin Feature Row
struct AdminFeatureRow: View {
    let title: String
    let description: String
    let icon: String
    let isEnabled: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon container
            RoundedRectangle(cornerRadius: 10)
                .fill(isEnabled ? Color.blue : Color.gray)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: icon)
                        .foregroundColor(.white)
                        .font(.system(size: 18, weight: .medium))
                )
            
            // Text content
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(isEnabled ? .primary : .secondary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if !isEnabled {
                Text("Coming Soon")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color(.systemGray5))
                    .cornerRadius(6)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray4), lineWidth: 1)
        )
        .opacity(isEnabled ? 1.0 : 0.6)
    }
}

struct AdminView_Previews: PreviewProvider {
    static var previews: some View {
        AdminView(user: User(
            id: UUID(),
            email: "dev@example.com",
            firstName: "Jane",
            lastName: "Smith",
            role: .developer
        ))
    }
} 
