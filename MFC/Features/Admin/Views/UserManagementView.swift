import SwiftUI

struct UserManagementView: View {
    let currentUser: User
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var selectedTab = 0
    @State private var pendingRequestCount = 0
    @State private var userStats = UserStats(totalUsers: 0, adminCount: 0, employeeCount: 0, clientCount: 0)
    
    var body: some View {
        VStack(spacing: 0) {
            // Tab picker
            tabPicker
            
            // Tab content
            TabView(selection: $selectedTab) {
                AccessRequestsView(currentUser: currentUser)
                    .tag(0)
                
                ActiveUsersView(currentUser: currentUser)
                    .tag(1)
                
                RoleManagementView()
                    .tag(2)
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
            
            // Stats section (proper placement)
            statsSection
        }
        .navigationTitle("User Management")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadInitialData()
        }
        .refreshable {
            await loadInitialData()
        }
    }
    
    // MARK: - Stats Section
    
    private var statsSection: some View {
        HStack(spacing: 16) {
            UserManagementStatCard(
                title: "Total Users",
                value: "\(userStats.totalUsers)",
                icon: "person.3.fill",
                color: .blue
            )
            
            UserManagementStatCard(
                title: "Pending Requests",
                value: "\(pendingRequestCount)",
                icon: "person.badge.plus",
                color: pendingRequestCount > 0 ? .red : .green
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Tab Picker
    
    private var tabPicker: some View {
        HStack(spacing: 0) {
            ForEach(Array(zip(tabTitles.indices, tabTitles)), id: \.0) { index, title in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = index
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tabIcons[index])
                            .font(.system(size: 20, weight: selectedTab == index ? .semibold : .medium))
                            .foregroundColor(selectedTab == index ? .blue : .secondary)
                        
                        HStack(spacing: 4) {
                            Text(title)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(selectedTab == index ? .blue : .secondary)
                            
                            // Badge for pending requests
                            if index == 0 && pendingRequestCount > 0 {
                                Text("\(pendingRequestCount)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(minWidth: 14, minHeight: 14)
                                    .background(Color.red)
                                    .clipShape(Circle())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .background(Color(.systemBackground))
    }
    
    private let tabTitles = ["Requests", "Users", "Roles"]
    private let tabIcons = ["person.badge.plus", "person.3", "key.fill"]
    
    // MARK: - Data Loading
    
    private func loadInitialData() async {
        print("UserManagementView: Starting to load initial data")
        // Only load lightweight stats, not detailed data
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await loadPendingRequestCount()
            }
            group.addTask {
                await loadUserCount() // Just get counts, not full user data
            }
        }
        print("UserManagementView: Finished loading initial data")
    }
    
    private func loadPendingRequestCount() async {
        print("UserManagementView: Loading pending request count")
        do {
            let count = try await accessRequestService.getPendingRequestCount()
            await MainActor.run {
                pendingRequestCount = count
                print("UserManagementView: Loaded pending request count: \(count)")
            }
        } catch {
            print("UserManagementView: Error loading pending request count: \(error)")
        }
    }
    
    private func loadUserCount() async {
        print("UserManagementView: Loading user stats")
        do {
            let stats = try await userManagementService.getUserStats()
            await MainActor.run {
                userStats = stats
                print("UserManagementView: Loaded user stats: \(stats.totalUsers) total users")
            }
        } catch {
            print("UserManagementView: Error loading user count: \(error)")
        }
    }
}

// MARK: - Supporting Views

struct UserManagementStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
}

#Preview {
    UserManagementView(currentUser: User(
        id: UUID(),
        email: "admin@example.com",
        firstName: "Admin",
        lastName: "User",
        role: .admin,
        phoneNumber: nil,
        avatarUrl: nil,
        dateOfBirth: nil,
        bio: nil,
        department: nil,
        position: nil
    ))
} 