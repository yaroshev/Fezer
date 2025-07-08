import SwiftUI

struct AddTeamMemberView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var teamManager = TeamManager.shared
    
    let team: Team
    let availableUsers: [User]
    
    @State private var selectedUsers: Set<UUID> = []
    @State private var defaultRole: TeamRole = .member
    @State private var searchText = ""
    @State private var positionFilter: String? = nil
    @State private var isAdding = false
    
    private var filteredUsers: [User] {
        availableUsers.filter { user in
            let fullName = "\(user.firstName ?? "") \(user.lastName ?? "").trimmingCharacters(in: .whitespaces)"
            let matchText = searchText.isEmpty || fullName.localizedCaseInsensitiveContains(searchText) || user.email.localizedCaseInsensitiveContains(searchText)
            let matchPos = positionFilter == nil || (user.position?.localizedCaseInsensitiveContains(positionFilter!) ?? false)
            return matchText && matchPos
        }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                headerSection
                
                // Role Selection
                roleSelectionSection
                
                // Search & Filter Section
                searchSection
                
                // Users List
                usersListSection
                
                // Add Button
                if !selectedUsers.isEmpty {
                    addButtonSection
                }
            }
            .navigationTitle("Add Team Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !selectedUsers.isEmpty {
                        Button {
                            Task {
                                await addSelectedMembers()
                            }
                        } label: {
                            if isAdding {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Text("Add (\(selectedUsers.count))")
                                    .fontWeight(.semibold)
                            }
                        }
                        .disabled(isAdding)
                    }
                }
            }
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        VStack(spacing: 8) {
            Text("Add members to \(team.name)")
                .font(.headline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            
            Text("Select users to add to the team")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }
    
    // MARK: - Role Selection Section
    private var roleSelectionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Default Role")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            Picker("Default Role", selection: $defaultRole) {
                ForEach(TeamRole.allCases, id: \.self) { role in
                    HStack {
                        Image(systemName: role.iconName)
                        Text(role.displayName)
                    }
                    .tag(role)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }
    
    // MARK: - Search & Filter Section
    private var searchSection: some View {
        HStack(spacing: 12) {
            SearchBar(text: $searchText, placeholder: "Search members")
            Menu {
                Button("All Positions") { positionFilter = nil }
                let positions = Set(availableUsers.compactMap { $0.position }).sorted()
                ForEach(positions, id: \.self) { pos in
                    Button(pos) { positionFilter = pos }
                }
            } label: {
                Image(systemName: positionFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    .font(.title3)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }
    
    // MARK: - Users List Section
    private var usersListSection: some View {
        List {
            if filteredUsers.isEmpty {
                emptyStateView
            } else {
                ForEach(filteredUsers) { user in
                    UserSelectionRowView(
                        user: user,
                        isSelected: selectedUsers.contains(user.id),
                        onToggle: {
                            toggleUserSelection(user.id)
                        }
                    )
                }
            }
        }
        .listStyle(PlainListStyle())
    }
    
    // MARK: - Empty State
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: searchText.isEmpty ? "person.3.sequence" : "magnifyingglass")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text(searchText.isEmpty ? "No Available Users" : "No Results")
                .font(.headline)
                .foregroundColor(.primary)
            
            Text(searchText.isEmpty ? 
                 "All users are already members of this team" : 
                 "No users match your search")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
    
    // MARK: - Add Button Section
    private var addButtonSection: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await addSelectedMembers()
                }
            } label: {
                HStack {
                    if isAdding {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "person.badge.plus")
                            .font(.title3)
                    }
                    
                    Text(isAdding ? "Adding..." : "Add \(selectedUsers.count) Member\(selectedUsers.count == 1 ? "" : "s")")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.green)
                .cornerRadius(16)
            }
            .disabled(isAdding)
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Methods
    private func toggleUserSelection(_ userId: UUID) {
        if selectedUsers.contains(userId) {
            selectedUsers.remove(userId)
        } else {
            selectedUsers.insert(userId)
        }
    }
    
    private func addSelectedMembers() async {
        isAdding = true
        
        var successCount = 0
        
        for userId in selectedUsers {
            let success = await teamManager.addTeamMember(
                teamId: team.id,
                userId: userId,
                role: defaultRole
            )
            
            if success {
                successCount += 1
            }
        }
        
        isAdding = false
        
        if successCount > 0 {
            dismiss()
        }
    }
}

// MARK: - User Selection Row View
struct UserSelectionRowView: View {
    let user: User
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                // User avatar
                AsyncImageView(url: user.fullAvatarUrl, size: 32, cornerRadius: 16)
                
                // User info
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(user.displayName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        Text(user.role.rawValue.capitalized)
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue)
                            .cornerRadius(3)
                    }
                    
                    Text(user.email)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                // Selection icon trailing
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? .green : .secondary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - SearchBar reusable (if not already in scope)
private struct SearchBar: View {
    @Binding var text: String
    var placeholder: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(placeholder, text: $text).autocapitalization(.none).disableAutocorrection(true)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
        }
        .padding(8)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

#Preview {
    AddTeamMemberView(
        team: Team(
            name: "Construction Team",
            description: "Main construction crew",
            createdBy: UUID()
        ),
        availableUsers: [
            User(
                id: UUID(),
                email: "john.doe@example.com",
                firstName: "John",
                lastName: "Doe",
                role: .employee
            ),
            User(
                id: UUID(),
                email: "jane.smith@example.com",
                firstName: "Jane",
                lastName: "Smith",
                role: .employee
            )
        ]
    )
} 