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
            VStack(alignment: .leading, spacing: 24) {
                if isEditing {
                    editingForm
                } else {
                    detailView
                }
            }
            .padding()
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
            MemberQuickSelectSheet(teamId: team.id, users: availableUsers) { showingAddMember = false }
        }
        .task {
            await loadTeamMembers()
            await loadAvailableUsers()
        }
    }
    
    // MARK: - Detail View
    private var detailView: some View {
        VStack(alignment: .leading, spacing: 24) {
            headerSection
            CardView { teamInfoSection }
            CardView { teamMembersSection }
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.blue)
                VStack(alignment: .leading, spacing: 4) {
                    Text(team.name)
                        .font(.title2.weight(.semibold))
                    if let leader = teamMembers.first(where: { $0.role == .leader }),
                       let leadUser = availableUsers.first(where: { $0.id == leader.userId }) {
                        HStack(spacing: 4) {
                            AsyncImageView(url: leadUser.fullAvatarUrl, size: 20, cornerRadius: 10)
                            Text("Lead: \(leadUser.displayName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                Label("\(teamMembers.count)", systemImage: "person.2.fill")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal,8).padding(.vertical,4)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
        }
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
                    
                    Text("No members yet")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical,20)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    ForEach(teamMembers) { member in
                        if let user = availableUsers.first(where: { $0.id == member.userId }) {
                            HStack(spacing: 12) {
                                AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(user.displayName)
                                        .font(.subheadline.weight(.medium))
                                    Text(member.role.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(member.role == .leader ? .orange : .secondary)
                                }
                                Spacer()
                            }
                            .padding(8)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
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
    
    // Reusable Card container
    private func CardView<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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

// MARK: - Reusable Search Bar (same as in CreateTeamView)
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

// MARK: - Quick Select Member Sheet
private struct MemberQuickSelectSheet: View {
    let teamId: UUID
    let users: [User]
    var onDismiss: () -> Void
    @State private var selectedIds: Set<UUID> = []
    @State private var defaultRole: TeamRole = .member
    @State private var searchText = ""
    @State private var positionFilter: String? = nil
    @State private var isSaving = false
    @StateObject private var teamManager = TeamManager.shared
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Role picker
                HStack {
                    Picker("Role", selection: $defaultRole) {
                        ForEach(TeamRole.allCases, id: \.self) { role in
                            Text(role.displayName).tag(role)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding()
                }
                // Search & filter
                HStack(spacing: 12) {
                    SearchBar(text: $searchText, placeholder: "Search")
                    Menu {
                        Button("All Positions") { positionFilter = nil }
                        let positions = Set(users.compactMap { $0.position }).sorted()
                        ForEach(positions, id: \.self) { pos in
                            Button(pos) { positionFilter = pos }
                        }
                    } label: {
                        Image(systemName: positionFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                            .font(.title3)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 4)
                // List
                List {
                    ForEach(users.filter { user in
                        (positionFilter == nil || (user.position?.localizedCaseInsensitiveContains(positionFilter!) ?? false)) &&
                        (searchText.isEmpty || user.displayName.localizedCaseInsensitiveContains(searchText) || user.email.localizedCaseInsensitiveContains(searchText))
                    }) { user in
                        Button {
                            if selectedIds.contains(user.id) {
                                selectedIds.remove(user.id)
                            } else {
                                selectedIds.insert(user.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(user.displayName).font(.subheadline.weight(.medium))
                                    Text(user.position ?? user.role.displayName).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: selectedIds.contains(user.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedIds.contains(user.id) ? .green : .secondary)
                                    .font(.title2)
                            }
                            .padding(.vertical,4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Add Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: save) {
                        if isSaving { ProgressView() } else { Text("Add (\(selectedIds.count))") }
                    }
                    .disabled(selectedIds.isEmpty || isSaving)
                }
            }
        }
    }
    private func save() {
        isSaving = true
        Task {
            for id in selectedIds {
                _ = await teamManager.addTeamMember(teamId: teamId, userId: id, role: defaultRole)
            }
            isSaving = false
            onDismiss()
        }
    }
} 
