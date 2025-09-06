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
                ActiveUsersView(currentUser: currentUser)
                    .tag(0)
                
                AccessRequestsView(currentUser: currentUser, onRequestCountChanged: {
                    await loadPendingRequestCount()
                })
                    .tag(1)
                
                RoleManagementView(currentUser: currentUser)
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
        VStack(spacing: 0) {
            Divider()
                .padding(.horizontal, 16)
            
            HStack(spacing: 20) {
                // Total Users
                CompactStatItem(
                    value: "\(userStats.totalUsers)",
                    label: "Users",
                    icon: "person.3.fill",
                    color: .blue
                )
                
                Divider()
                    .frame(height: 30)
                
                // Pending Requests
                CompactStatItem(
                    value: "\(pendingRequestCount)",
                    label: "Pending",
                    icon: "person.badge.plus",
                    color: pendingRequestCount > 0 ? .red : .gray
                )
                
                Divider()
                    .frame(height: 30)
                
                // Active Staff
                CompactStatItem(
                    value: "\(userStats.adminCount + userStats.employeeCount)",
                    label: "Staff",
                    icon: "briefcase.fill",
                    color: .orange
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(.secondarySystemBackground))
        }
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
                            if index == 1 && pendingRequestCount > 0 {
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
    
    private let tabTitles = ["Users", "Requests", "Roles"]
    private let tabIcons = ["person.3", "person.badge.plus", "key.fill"]
    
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

private struct CompactStatItem: View {
    let value: String
    let label: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundColor(color)
                
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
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