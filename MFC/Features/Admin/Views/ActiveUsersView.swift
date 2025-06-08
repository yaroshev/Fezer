import SwiftUI

struct ActiveUsersView: View {
    let currentUser: User
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var users: [User] = []
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var hasLoadedOnce = false
    @State private var errorMessage: String?
    @State private var selectedUser: User?
    @State private var showingAddUserSheet = false
    
    var filteredUsers: [User] {
        if searchText.isEmpty {
            return users
        } else {
            return users.filter { user in
                user.displayName.localizedCaseInsensitiveContains(searchText) ||
                user.email.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search Bar
            searchBar
            
            if isLoading && !hasLoadedOnce {
                loadingView
            } else if filteredUsers.isEmpty {
                emptyStateView
            } else {
                usersList
            }
        }
        .onAppear {
            if !hasLoadedOnce {
                Task {
                    await loadUsers()
                }
            }
        }
        .refreshable {
            await loadUsers()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingAddUserSheet = true
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                }
            }
        }
        .sheet(item: $selectedUser) { user in
            NavigationView {
                UserEditSheet(
                    user: user,
                    currentUser: currentUser,
                    onUserUpdated: {
                        await loadUsers()
                    }
                )
            }
        }
        .sheet(isPresented: $showingAddUserSheet) {
            NavigationView {
                AddUserSheet(
                    currentUser: currentUser,
                    onUserAdded: {
                        await loadUsers()
                    }
                )
            }
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
            
            TextField("Search users...", text: $searchText)
                .textFieldStyle(PlainTextFieldStyle())
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(10)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            
            Text("Loading users...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: searchText.isEmpty ? "person.3" : "magnifyingglass")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text(searchText.isEmpty ? "No Users Found" : "No Search Results")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(searchText.isEmpty ? "No users have been created yet" : "Try adjusting your search terms")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Users List
    
    private var usersList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(filteredUsers) { user in
                    UserCard(
                        user: user,
                        isCurrentUser: user.id == currentUser.id,
                        onTap: {
                            selectedUser = user
                        }
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - Data Loading
    
    private func loadUsers() async {
        print("ActiveUsersView: Starting to load users")
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedUsers = try await userManagementService.fetchAllUsers()
            await MainActor.run {
                users = fetchedUsers
                isLoading = false
                hasLoadedOnce = true
                print("ActiveUsersView: Successfully loaded \(fetchedUsers.count) users")
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isLoading = false
                hasLoadedOnce = true
                print("ActiveUsersView: Error loading users: \(error)")
            }
        }
    }
}

// MARK: - User Card

struct UserCard: View {
    let user: User
    let isCurrentUser: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                // Header with name and role
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(user.displayName)
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            if isCurrentUser {
                                Text("(You)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.blue.opacity(0.2))
                                    .foregroundColor(.blue)
                                    .cornerRadius(4)
                            }
                        }
                        
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 4) {
                        UserRoleBadge(role: user.role)
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                
                // User info
                HStack(spacing: 16) {
                    UserInfoPill(
                        icon: "person.circle",
                        text: user.role.displayName,
                        color: roleColor(for: user.role)
                    )
                    
                    Spacer()
                    
                    Text("Tap to edit")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func roleColor(for role: User.UserRole) -> Color {
        switch role {
        case .admin:
            return .purple
        case .employee:
            return .orange
        case .client:
            return .green
        }
    }
}

// MARK: - User Role Badge

struct UserRoleBadge: View {
    let role: User.UserRole
    
    private var roleColor: Color {
        switch role {
        case .admin:
            return .purple
        case .employee:
            return .orange
        case .client:
            return .green
        }
    }
    
    var body: some View {
        Text(role.displayName)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(roleColor)
            .cornerRadius(6)
    }
}

// MARK: - User Info Pill

struct UserInfoPill: View {
    let icon: String
    let text: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(color)
            
            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

#Preview {
    ActiveUsersView(currentUser: User(
        id: UUID(),
        email: "admin@example.com",
        firstName: "Admin",
        lastName: "User",
        role: .admin
    ))
} 