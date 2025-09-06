import SwiftUI

struct ActiveUsersView: View {
    let currentUser: User
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var users: [User] = []
    @State private var searchText = ""
    @State private var roleFilter: User.UserRole? = nil
    @State private var isLoading = false
    @State private var hasLoadedOnce = false
    @State private var errorMessage: String?
    @State private var selectedUser: User?
    @State private var showingAddUserSheet = false
    
    var filteredUsers: [User] {
        var results = users
        
        // Apply role filter first (if any)
        if let roleFilter = roleFilter {
            results = results.filter { $0.role == roleFilter }
        }
        
        // Apply text search filter
        if !searchText.isEmpty {
            results = results.filter { user in
                user.displayName.localizedCaseInsensitiveContains(searchText) ||
                user.email.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        return results
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search Bar
            searchBar
            
            // Role Filter Picker
            roleFilterPicker
            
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
    
    // MARK: - Role Filter Picker
    
    private var roleFilterPicker: some View {
        Picker("Role", selection: $roleFilter) {
            Text("All").tag(nil as User.UserRole?)
            ForEach(User.UserRole.allCases, id: \.self) { role in
                Text(role.displayName).tag(Optional(role))
            }
        }
        .pickerStyle(SegmentedPickerStyle())
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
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
        VStack(spacing: 0) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    // Main content
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(user.displayName)
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            if isCurrentUser {
                                Text("(You)")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.blue.opacity(0.2))
                                    .foregroundColor(.blue)
                                    .cornerRadius(4)
                            }
                            
                            Spacer()
                            
                            UserRoleBadge(role: user.role)
                        }
                        
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    // Edit indicator
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.blue)
                }
                .padding(16)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Thin separator for dark mode
            Divider()
                .padding(.horizontal, 16)
                .padding(.top, 8)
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
        case .developer:
            return .indigo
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

#Preview {
    ActiveUsersView(currentUser: User(
        id: UUID(),
        email: "admin@example.com",
        firstName: "Admin",
        lastName: "User",
        role: .admin
    ))
} 