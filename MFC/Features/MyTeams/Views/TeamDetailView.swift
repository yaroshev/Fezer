import SwiftUI

struct TeamDetailView: View {
    @StateObject private var teamManager = TeamManager.shared
    @StateObject private var userManager = UserManagementService.shared
    
    let team: Team
    
    @State private var isEditing = false
    @State private var name: String
    @State private var description: String
    // Removed isActive state since teams no longer have active/inactive status
    @State private var isSaving = false
    @State private var showingDeleteAlert = false
    @State private var showingAddMember = false
    @State private var availableUsers: [User] = []
    @State private var isLoadingUsers = false
    
    init(team: Team) {
        self.team = team
        self._name = State(initialValue: team.name)
        self._description = State(initialValue: team.description ?? "")
        // Removed isActive initialization
    }
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var hasChanges: Bool {
        name != team.name ||
        description != (team.description ?? "") ||
                    false // Removed isActive comparison
    }
    
    private var teamMembers: [TeamMember] {
        teamManager.getTeamMembers(for: team.id)
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if isEditing {
                    editingForm
                } else {
                    detailView
                }
                
                Spacer(minLength: 20)
            }
            .padding(.horizontal, 20)
        }
        .navigationTitle(isEditing ? "Edit Team" : "Team Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if isEditing {
                    Button("Cancel") {
                        cancelEditing()
                    }
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                if isEditing {
                    Button {
                        Task {
                            await saveChanges()
                        }
                    } label: {
                        if isSaving {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("Save")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(!isFormValid || !hasChanges || isSaving)
                } else {
                    Menu {
                        Button {
                            isEditing = true
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        
                        Button {
                            showingAddMember = true
                        } label: {
                            Label("Add Member", systemImage: "person.badge.plus")
                        }
                        
                        Button {
                            Task {
                                await teamManager.toggleTeamStatus(id: team.id)
                            }
                        } label: {
                            Label(
                                                        "Delete Team",
                        systemImage: "trash.circle"
                            )
                        }
                        
                        Divider()
                        
                        Button(role: .destructive) {
                            showingDeleteAlert = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .alert("Delete Team", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    let success = await teamManager.deleteTeam(id: team.id)
                    if success {
                        // Navigate back handled by parent view
                    }
                }
            }
        } message: {
            Text("Are you sure you want to delete this team? This action cannot be undone.")
        }
        .alert("Error", isPresented: $teamManager.showingError) {
            Button("OK") {
                teamManager.clearError()
            }
        } message: {
            Text(teamManager.errorMessage ?? "An error occurred")
        }
        .sheet(isPresented: $showingAddMember) {
            AddTeamMemberView(team: team, availableUsers: availableUsers)
        }
        .task {
            await loadTeamMembers()
            await loadAvailableUsers()
        }
    }
    
    // MARK: - Detail View
    private var detailView: some View {
        VStack(spacing: 16) {
            // Header Section
            headerSection
            
            // Team Info
            teamInfoSection
            
            // Team Members Section
            teamMembersSection
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            Text(team.name)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Spacer()
            
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
    
    // MARK: - Team Info Section
    private var teamInfoSection: some View {
        VStack(spacing: 16) {
            // Description
            if let description = team.description, !description.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Description", systemImage: "text.alignleft")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                }
            }
            
            // Created info
            VStack(alignment: .leading, spacing: 8) {
                Label("Created", systemImage: "calendar")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                HStack {
                    Text(team.formattedCreatedDate)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if let creatorName = team.createdByName {
                        Text("by \(creatorName)")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
            
            // Status
            VStack(alignment: .leading, spacing: 8) {
                Label("Status", systemImage: "power")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                HStack {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 12, height: 12)
                    
                    Text("Active")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
        }
    }
    
    // MARK: - Team Members Section
    private var teamMembersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Team Members (\(teamMembers.count))", systemImage: "person.3")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button {
                    showingAddMember = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.green)
                }
            }
            
            if teamMembers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "person.3.sequence")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    
                    Text("No team members")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Button {
                        showingAddMember = true
                    } label: {
                        Text("Add Members")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.green)
                            .cornerRadius(6)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(teamMembers) { member in
                        TeamMemberRowView(
                            member: member,
                            canEdit: teamManager.canManageTeams || teamManager.isTeamLeader(of: team.id),
                            onRoleChange: { newRole in
                                Task {
                                    await teamManager.updateTeamMemberRole(
                                        teamId: team.id,
                                        userId: member.userId,
                                        role: newRole
                                    )
                                }
                            },
                            onRemove: {
                                Task {
                                    await teamManager.removeTeamMember(
                                        teamId: team.id,
                                        userId: member.userId
                                    )
                                }
                            }
                        )
                    }
                }
            }
        }
    }
    
    // MARK: - Editing Form
    private var editingForm: some View {
        VStack(spacing: 24) {
            // Team Name
            VStack(alignment: .leading, spacing: 8) {
                Label("Team Name", systemImage: "person.3")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter team name", text: $name)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
            }
            
            // Description
            VStack(alignment: .leading, spacing: 8) {
                Label("Description", systemImage: "text.alignleft")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter team description (optional)", text: $description, axis: .vertical)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .lineLimit(3...6)
            }
            
            // Removed status toggle since teams no longer have active/inactive status
        }
    }
    
    // MARK: - Actions
    private func cancelEditing() {
        name = team.name
        description = team.description ?? ""
        // Removed isActive assignment
        isEditing = false
    }
    
    private func saveChanges() async {
        isSaving = true
        
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        var updatedTeam = team
        updatedTeam.name = trimmedName
        updatedTeam.description = trimmedDescription.isEmpty ? nil : trimmedDescription
        // Removed isActive assignment
        
        let success = await teamManager.updateTeam(updatedTeam)
        
        isSaving = false
        
        if success {
            isEditing = false
        }
    }
    
    // MARK: - Load Data
    private func loadTeamMembers() async {
        await teamManager.loadTeamMembers(for: team.id)
    }
    
    private func loadAvailableUsers() async {
        isLoadingUsers = true
        
        do {
            let allUsers = try await userManager.fetchAllUsers()
            // Filter out users who are already team members
            let memberUserIds = Set(teamMembers.map { $0.userId })
            availableUsers = allUsers.filter { !memberUserIds.contains($0.id) }
        } catch {
            print("Failed to load users: \(error)")
            availableUsers = []
        }
        
        isLoadingUsers = false
    }
}

#Preview {
    NavigationView {
        TeamDetailView(team: Team(
            name: "Construction Team",
            description: "Main construction crew for building projects",
            createdBy: UUID(),
            createdByName: "John Doe", memberCount: 5
        ))
    }
} 
