import SwiftUI
import Supabase

// Allow Int to be used with `.sheet(item:)` by making it Identifiable
extension Int: Identifiable {
    public var id: Int { self }
}

// MARK: - Local Subteam Model (not yet persisted)
private struct Subteam: Identifiable, Hashable {
    var id = UUID()
    var name: String = ""
    var leadId: UUID? = nil
    var memberIds: Set<UUID> = []
}

// MARK: - API Models for Squad persistence

struct CreateTeamView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var teamManager = TeamManager.shared
    @StateObject private var userManager = UserManagementService.shared
    @StateObject private var projectManager = ProjectManager.shared
    
    @State private var name = ""
    @State private var description = ""
    @State private var isSaving = false
    @State private var isLoadingUsers = false
    @State private var isLoadingProjects = false
    @State private var availableUsers: [User] = []
    @State private var availableProjects: [Project] = []
    @State private var selectedProjects: Set<UUID> = [] // projectIds
    @State private var showingAddMember = false
    @State private var showingAddProject = false
    
    // Form state
    @State private var teamLeadId: UUID? = nil
    @State private var selectedMemberIds: Set<UUID> = []
    
    // Search text for pickers
    @State private var memberSearchText = ""
    @State private var projectSearchText = ""
    @State private var memberPositionFilter: String? = nil
    
    // Squads
    @State private var subteams: [Subteam] = []
    @State private var editingSubteamIndex: Int? = nil
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var isNameUnique: Bool {
        teamManager.isTeamNameUnique(name)
    }
    
    private var selectedUsers: [User] {
        var ids = selectedMemberIds
        if let lead = teamLeadId { ids.insert(lead) }
        for squad in subteams {
            if let l = squad.leadId { ids.insert(l) }
            ids.formUnion(squad.memberIds)
        }
        return availableUsers.filter { ids.contains($0.id) }
    }
    
    private var assignedProjects: [Project] {
        availableProjects.filter { selectedProjects.contains($0.id) }
    }
    
    // Computed helper texts
    private var teamLeadName: String? {
        teamLeadId.flatMap { id in availableUsers.first { $0.id == id }?.displayName }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.green)
                        
                        Text("Create New Team")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Set up a new team in seconds")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                    
                    // Form
                    VStack(alignment: .leading, spacing: 24) {
                        generalInfoCard
                        subteamsCard
                        teamMembersCard
                        projectAssignmentCard
                    }
                    .padding(.horizontal)
                    
                    Spacer(minLength: 40)
                }
            }
            .navigationTitle("New Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await createTeam()
                        }
                    } label: {
                        if isSaving {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("Create")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(!isFormValid || !isNameUnique || isSaving)
                }
            }
            .alert("Error", isPresented: $teamManager.showingError) {
                Button("OK") {
                    teamManager.clearError()
                }
            } message: {
                Text(teamManager.errorMessage ?? "Failed to create team")
            }
            .sheet(isPresented: $showingAddMember) {
                addMemberSheet
            }
            .sheet(isPresented: $showingAddProject) {
                addProjectSheet
            }
            .sheet(item: $editingSubteamIndex) { index in
                subteamEditorSheet(for: index)
            }
            // Make sure no lingering error alert is left active when the sheet is dismissed
            .onDisappear {
                teamManager.clearError()
            }
            .task {
                await loadData()
            }
        }
    }
    
    // MARK: - Team Members Section
    private var teamMembersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Members", systemImage: "person.2")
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
                .disabled(isLoadingUsers)
            }
            
            if selectedUsers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "person.2.badge.plus")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    
                    Text("No team members added")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Text("You will be added as team leader automatically")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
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
                    .disabled(isLoadingUsers)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(selectedUsers) { user in
                        selectedMemberRow(user: user)
                    }
                }
            }
        }
    }
    
    // MARK: - Project Assignment Section
    private var projectAssignmentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Projects", systemImage: "building.2")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button {
                    showingAddProject = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                .disabled(isLoadingProjects || availableProjects.isEmpty)
            }
            
            if assignedProjects.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "building.2.badge.plus")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    
                    if availableProjects.isEmpty && !isLoadingProjects {
                        Text("No projects available")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("You can assign projects later")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("No projects assigned")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("Assign projects now or add them later")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        
                        if !availableProjects.isEmpty {
                            Button {
                                showingAddProject = true
                            } label: {
                                Text("Assign Projects")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.blue)
                                    .cornerRadius(6)
                            }
                            .disabled(isLoadingProjects)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(assignedProjects) { project in
                        assignedProjectRow(project: project)
                    }
                }
            }
        }
    }
    
    // MARK: - Selected Member Row
    private func selectedMemberRow(user: User) -> some View {
        HStack(spacing: 12) {
            // User Avatar
            RoundedRectangle(cornerRadius: 8)
                .fill(user.id == teamLeadId ? Color.orange : Color.blue)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: user.id == teamLeadId ? "star.fill" : "person.fill")
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .medium))
                )
            
            // User Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(user.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Role Badge
                    Text(user.id == teamLeadId ? "Leader" : "Member")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(user.id == teamLeadId ? Color.orange : Color.blue)
                        .cornerRadius(4)
                }
                
                HStack(spacing: 8) {
                    Text(user.email)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("• \(user.role.displayName)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Remove button
            Button(role: .destructive) {
                if user.id == teamLeadId {
                    teamLeadId = nil
                } else {
                    selectedMemberIds.remove(user.id)
                }
            } label: {
                Image(systemName: "minus.circle")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    // MARK: - Assigned Project Row
    private func assignedProjectRow(project: Project) -> some View {
        HStack(spacing: 12) {
            // Project Icon
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.blue)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "building.2")
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .medium))
                )
            
            // Project Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(project.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // Status Badge
                    Text("Assigned")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.green)
                        .cornerRadius(4)
                }
                
                if let description = project.description {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                if let location = project.location {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .font(.caption2)
                            .foregroundColor(.blue)
                        
                        Text(location)
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            // Remove Project
            Button {
                selectedProjects.remove(project.id)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.red)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    // MARK: - Add Member Sheet
    private var addMemberSheet: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SearchBar(text: $memberSearchText, placeholder: "Search members")
                    Menu {
                        Button("All Positions") { memberPositionFilter = nil }
                        let positions = Set(availableUsers.compactMap { $0.position }).sorted()
                        ForEach(positions, id: \.self) { pos in
                            Button(pos) { memberPositionFilter = pos }
                        }
                    } label: {
                        Image(systemName: memberPositionFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                            .font(.title3)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                List {
                    if isLoadingUsers {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Loading users...")
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                    } else {
                        ForEach(filteredCandidateUsers) { user in
                            Button {
                                if selectedMemberIds.contains(user.id) {
                                    selectedMemberIds.remove(user.id)
                                } else {
                                    selectedMemberIds.insert(user.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    // User Avatar
                                    AsyncImageView(url: user.fullAvatarUrl, size: 40, cornerRadius: 20)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(user.displayName)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)
                                        
                                        HStack(spacing: 8) {
                                            Text(user.email)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                            
                                            UserRoleBadge(role: user.role)
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: selectedMemberIds.contains(user.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedMemberIds.contains(user.id) ? .green : .secondary)
                                        .font(.title2)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Select Members")
        }
    }
    
    // MARK: - Add Project Sheet
    private var addProjectSheet: some View {
        NavigationView {
            VStack(spacing: 0) {
                SearchBar(text: $projectSearchText, placeholder: "Search projects")
                    .padding(.horizontal)
                    .padding(.top, 8)
                List {
                    if isLoadingProjects {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Loading projects...")
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                    } else {
                        ForEach(availableProjects.filter { project in
                            projectSearchText.isEmpty ? true : project.name.localizedCaseInsensitiveContains(projectSearchText)
                        }) { project in
                            Button {
                                if selectedProjects.contains(project.id) {
                                    selectedProjects.remove(project.id)
                                } else {
                                    selectedProjects.insert(project.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    // Project Icon
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.blue)
                                        .frame(width: 40, height: 40)
                                        .overlay(
                                            Image(systemName: "building.2")
                                                .foregroundColor(.white)
                                                .font(.system(size: 16, weight: .medium))
                                        )
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(project.name)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)
                                        
                                        if let description = project.description {
                                            Text(description)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .lineLimit(1)
                                        }
                                        
                                        if let location = project.location {
                                            HStack(spacing: 4) {
                                                Image(systemName: "location")
                                                    .font(.caption2)
                                                    .foregroundColor(.blue)
                                                
                                                Text(location)
                                                    .font(.caption)
                                                    .foregroundColor(.blue)
                                            }
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: selectedProjects.contains(project.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedProjects.contains(project.id) ? .green : .secondary)
                                        .font(.title2)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Select Projects")
        }
    }
    
    // MARK: - Actions
    private func createTeam() async {
        isSaving = true
        
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let team = Team(
            name: trimmedName,
            description: trimmedDescription.isEmpty ? nil : trimmedDescription,
            createdBy: UUID() // overridden inside manager
        )
        
        let success = await teamManager.createTeam(team)

        if success {
            let currentUserId = AuthManager.shared.currentUser?.id

            // Add team lead if it is different from the creator (the creator is already inserted as leader by TeamManager)
            if let leadId = teamLeadId, leadId != currentUserId {
                let _ = await teamManager.addTeamMember(teamId: team.id, userId: leadId, role: .leader)
                await MainActor.run { teamManager.clearError() }
            }

            // Collect all member IDs (quick-select + squads) and avoid duplicates
            var allMemberIds = selectedMemberIds
            for squad in subteams {                // include squad selections
                if let lId = squad.leadId { allMemberIds.insert(lId) }
                allMemberIds.formUnion(squad.memberIds)
            }

            var processedIds: Set<UUID> = []
            for memberId in allMemberIds {
                // Skip if creator or chosen lead or we already inserted this ID
                if memberId == currentUserId || memberId == teamLeadId || processedIds.contains(memberId) { continue }

                let _ = await teamManager.addTeamMember(teamId: team.id, userId: memberId, role: .member)
                await MainActor.run { teamManager.clearError() }
                processedIds.insert(memberId)
            }

            // Reset any error flags before we dismiss to prevent SwiftUI from trying to present an alert on a deallocated view hierarchy
            await MainActor.run { teamManager.clearError() }

            // Assign team to selected projects
            for projectId in selectedProjects {
                let _ = await teamManager.assignTeamToProject(teamId: team.id, projectId: projectId)
                await MainActor.run { teamManager.clearError() }
            }

            // -------------------------------------------------
            // Persist Squads and Squad Members
            // -------------------------------------------------
            do {
                let supabase = SupabaseService.shared.supabaseClient
                let isoFormatter = ISO8601DateFormatter()

                for squad in subteams where !squad.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let squadId = UUID()

                    let squadInsert = SquadInsert(
                        id: squadId.uuidString,
                        team_id: team.id.uuidString,
                        name: squad.name,
                        lead_id: squad.leadId?.uuidString,
                        created_at: isoFormatter.string(from: Date()),
                        created_by: currentUserId?.uuidString ?? "",
                        updated_at: isoFormatter.string(from: Date())
                    )

                    // Insert squad row
                    try await supabase.database
                        .schema("api")
                        .from("squads")
                        .insert(squadInsert)
                        .execute()

                    // Insert lead as squad member if present
                    if let leadId = squad.leadId {
                        let leadMember = SquadMemberInsert(
                            id: UUID().uuidString,
                            squad_id: squadId.uuidString,
                            user_id: leadId.uuidString,
                            role: "lead",
                            joined_at: isoFormatter.string(from: Date())
                        )

                        try await supabase.database
                            .schema("api")
                            .from("squad_members")
                            .insert(leadMember)
                            .execute()
                    }

                    // Insert other squad members
                    for memberId in squad.memberIds where memberId != squad.leadId {
                        let memberInsert = SquadMemberInsert(
                            id: UUID().uuidString,
                            squad_id: squadId.uuidString,
                            user_id: memberId.uuidString,
                            role: "member",
                            joined_at: isoFormatter.string(from: Date())
                        )

                        try await supabase.database
                            .schema("api")
                            .from("squad_members")
                            .insert(memberInsert)
                            .execute()
                    }
                }
            } catch {
                print("❌ Failed to persist squads: \(error)")
                await MainActor.run {
                    teamManager.errorMessage = error.localizedDescription
                    teamManager.showingError = true
                }
            }
        }
        
        isSaving = false
        
        if success {
            dismiss()
        }
    }
    
    private func loadData() async {
        await loadAvailableUsers()
        await loadAvailableProjects()
        await teamManager.loadTeams()
    }
    
    private func loadAvailableUsers() async {
        isLoadingUsers = true
        
        do {
            availableUsers = try await userManager.fetchAllUsers()
        } catch {
            print("Failed to load users: \(error)")
            availableUsers = []
        }
        
        isLoadingUsers = false
    }
    
    private func loadAvailableProjects() async {
        isLoadingProjects = true
        
        // Load projects from ProjectManager
        await projectManager.loadProjects()
        availableProjects = projectManager.projects
        
        isLoadingProjects = false
    }
    
    // MARK: - Card Views
    private var generalInfoCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Team Name
                VStack(alignment: .leading, spacing: 8) {
                    Text("Team Name")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Enter team name", text: $name)
                        .font(.body)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                if !name.isEmpty && !isNameUnique {
                    Text("A team with this name already exists")
                        .font(.caption)
                        .foregroundColor(.red)
                }
                // Description
                VStack(alignment: .leading, spacing: 8) {
                    Text("Description")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Enter team description", text: $description, axis: .vertical)
                        .font(.body)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .lineLimit(3...6)
                }
                // Team Lead
                VStack(alignment: .leading, spacing: 8) {
                    Text("Team Lead")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Menu {
                        Button("None") { teamLeadId = nil }
                        ForEach(availableUsers, id: \.id) { user in
                            Button(user.displayName) {
                                teamLeadId = user.id
                            }
                        }
                    } label: {
                        HStack {
                            Text(teamLeadName ?? "Select Team Lead")
                                .foregroundStyle(teamLeadName == nil ? .secondary : .primary)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
    }

    private var subteamsCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Squads")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        // Add new squad and open editor
                        subteams.append(Subteam())
                        editingSubteamIndex = subteams.count - 1
                    } label: {
                        Label("New", systemImage: "plus.circle.fill")
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .foregroundStyle(.blue)
                    }
                }

                if subteams.isEmpty {
                    Text("No squads added")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(subteams.indices, id: \.self) { idx in
                                subteamCard(for: idx)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func subteamCard(for index: Int) -> some View {
        let sub = subteams[index]
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sub.name.isEmpty ? "New Squad" : sub.name)
                            .font(.headline)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        if let lead = sub.leadId, let leadUser = availableUsers.first(where: { $0.id == lead }) {
                            HStack(spacing: 6) {
                                AsyncImageView(url: leadUser.fullAvatarUrl, size: 20, cornerRadius: 10)
                                Text(leadUser.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    Spacer()
                    HStack(spacing: 12) {
                        Button { editingSubteamIndex = index } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.blue)
                        }
                        Button {
                            withAnimation { subteams.remove(atOffsets: IndexSet(integer: index)) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.red)
                        }
                    }
                }
                Spacer()
                HStack {
                    Spacer()
                    Label("\(sub.memberIds.count)", systemImage: "person.2.fill")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue)
                        .clipShape(Capsule())
                }
            }
            .padding(12)
        }
        .frame(width: 170, height: 120)
        .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 2)
    }

    // MARK: - Squad Editor Sheet
    @ViewBuilder
    private func subteamEditorSheet(for index: Int) -> some View {
        let binding = Binding<Subteam>(
            get: { subteams[index] },
            set: { subteams[index] = $0 }
        )
        SquadEditorView(squad: binding, users: availableUsers) { saved in
            // On dismiss: if squad empty remove
            if !saved {
                if subteams.indices.contains(index) {
                    let s = subteams[index]
                    if s.name.trimmingCharacters(in: .whitespaces).isEmpty && s.leadId == nil && s.memberIds.isEmpty {
                        subteams.remove(at: index)
                    }
                }
            }
            editingSubteamIndex = nil
        }
    }

    private struct SquadEditorView: View {
        @Binding var squad: Subteam
        let users: [User]
        /// Pass `true` if saved, `false` on cancel
        var onDismiss: (Bool) -> Void
        @State private var searchText = ""
        @State private var positionFilter: String? = nil
        @Environment(\.dismiss) private var dismiss
        var body: some View {
            NavigationView {
                VStack(spacing: 0) {
                    // Details card
                    Form {
                        Section("Info") {
                            TextField("Squad name", text: $squad.name)
                            Picker("Lead", selection: $squad.leadId) {
                                Text("None").tag(UUID?.none)
                                ForEach(users, id: \.id) { user in
                                    Text(user.displayName).tag(Optional(user.id))
                                }
                            }
                        }
                    }
                    .frame(height: 150)
                    .scrollContentBackground(.hidden)
                    .background(Color(.systemBackground))

                    // Search + Filter
                    HStack(spacing: 12) {
                        SearchBar(text: $searchText, placeholder: "Search members")
                        Menu {
                            Button("All") { positionFilter = nil }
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
                    .padding(.top, 6)

                    List {
                        ForEach(users.filter { user in
                            user.id != squad.leadId &&
                            (positionFilter == nil || (user.position?.localizedCaseInsensitiveContains(positionFilter!) ?? false)) &&
                            (searchText.isEmpty || user.displayName.localizedCaseInsensitiveContains(searchText) || user.email.localizedCaseInsensitiveContains(searchText))
                        }) { user in
                            Button {
                                if squad.memberIds.contains(user.id) {
                                    squad.memberIds.remove(user.id)
                                } else {
                                    squad.memberIds.insert(user.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImageView(url: user.fullAvatarUrl, size: 32, cornerRadius: 16)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(user.displayName)
                                            .font(.subheadline)
                                            .foregroundColor(.primary)
                                        Text(user.role.displayName)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: squad.memberIds.contains(user.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(squad.memberIds.contains(user.id) ? .green : .secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(Color(.systemBackground))
                }
                .navigationTitle(squad.name.isEmpty ? "New Squad" : squad.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") { onDismiss(false); dismiss() }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") { onDismiss(true); dismiss() }
                            .disabled(squad.name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .background(Color(.systemBackground))
        }
    }

    // Reusable Card container
    private func CardView<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Card wrappers
    private var teamMembersCard: some View {
        CardView { teamMembersSection }
    }

    private var projectAssignmentCard: some View {
        CardView { projectAssignmentSection }
    }
}

// MARK: - Filtering Helpers
private extension CreateTeamView {
    var filteredCandidateUsers: [User] {
        availableUsers.filter { user in
            let notLeader = user.id != teamLeadId
            let notSelected = !selectedMemberIds.contains(user.id)
            let matchesPosition = memberPositionFilter == nil || (user.position?.localizedCaseInsensitiveContains(memberPositionFilter!) ?? false)
            let matchesSearch = memberSearchText.isEmpty ||
                user.displayName.localizedCaseInsensitiveContains(memberSearchText) ||
                user.email.localizedCaseInsensitiveContains(memberSearchText)
            return notLeader && notSelected && matchesPosition && matchesSearch
        }
    }
}

// CustomTextFieldStyle is already defined in CreateProjectView.swift

// MARK: - Reusable Search Bar
private struct SearchBar: View {
    @Binding var text: String
    var placeholder: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(8)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

#Preview {
    CreateTeamView()
} 
