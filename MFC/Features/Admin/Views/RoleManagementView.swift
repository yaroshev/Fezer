import SwiftUI

struct RoleManagementView: View {
    let currentUser: User
    @StateObject private var positionService = PositionManagementService.shared
    @State private var selectedTab = 0
    @State private var positions: [PositionWithUsers] = []
    @State private var isLoading = false
    @State private var showingCreatePosition = false
    @State private var errorMessage: String?
    
    var body: some View {
        VStack(spacing: 0) {
            // Tab picker
            tabPicker
            
            // Tab content
            TabView(selection: $selectedTab) {
                // Roles tab
                rolesView
                    .tag(0)
                
                // Positions tab
                positionsView
                    .tag(1)
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        }
        .navigationTitle("Role & Position Management")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if selectedTab == 1 {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingCreatePosition = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                }
            }
        }
        .task {
            await loadPositions()
        }
        .refreshable {
            await loadPositions()
        }
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showingCreatePosition) {
            CreatePositionSheet(currentUser: currentUser) {
                await loadPositions()
            }
        }
    }
    
    // MARK: - Tab Picker
    
    private var tabPicker: some View {
        HStack(spacing: 0) {
            TabButton(title: "Roles", isSelected: selectedTab == 0) {
                selectedTab = 0
            }
            
            TabButton(title: "Positions", isSelected: selectedTab == 1) {
                selectedTab = 1
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Roles View
    
    private var rolesView: some View {
        VStack(spacing: 24) {
            Image(systemName: "key.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            VStack(spacing: 12) {
                Text("Role Management")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("User roles define access levels and permissions within the system.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            VStack(spacing: 16) {
                Text("Current Roles:")
                    .font(.headline)
                    .fontWeight(.medium)
                
                VStack(spacing: 8) {
                    RoleInfoCard(
                        title: "Admin",
                        description: "Full system access and user management",
                        color: .purple
                    )
                    
                    RoleInfoCard(
                        title: "Employee",
                        description: "Standard access to work features",
                        color: .orange
                    )
                    
                    RoleInfoCard(
                        title: "Client",
                        description: "Limited access to client-specific features",
                        color: .green
                    )
                }
            }
            
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Positions View
    
    private var positionsView: some View {
        Group {
            if isLoading {
                loadingView
            } else if positions.isEmpty {
                emptyPositionsView
            } else {
                positionsListView
            }
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading positions...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var emptyPositionsView: some View {
        VStack(spacing: 24) {
            Image(systemName: "briefcase")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            VStack(spacing: 12) {
                Text("No Positions Yet")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Create positions to organize your team and assign users to specific roles within your organization.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            Button {
                showingCreatePosition = true
            } label: {
                HStack {
                    Image(systemName: "plus")
                    Text("Create First Position")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color.blue)
                .cornerRadius(8)
            }
            
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var positionsListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(positions) { positionWithUsers in
                    PositionCard(
                        positionWithUsers: positionWithUsers,
                        currentUser: currentUser,
                        onUpdate: {
                            await loadPositions()
                        }
                    )
                }
            }
            .padding(16)
        }
    }
    
    // MARK: - Actions
    
    private func loadPositions() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let fetchedPositions = try await positionService.fetchPositionsWithUsers()
            await MainActor.run {
                positions = fetchedPositions
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load positions: \(error.localizedDescription)"
            }
        }
    }
}

struct RoleInfoCard: View {
    let title: String
    let description: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

#Preview {
    RoleManagementView(currentUser: User(
        id: UUID(),
        email: "admin@example.com",
        firstName: "Admin",
        lastName: "User",
        role: .admin
    ))
} 