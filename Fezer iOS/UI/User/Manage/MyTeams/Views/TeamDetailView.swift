import SwiftUI
import Supabase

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
    @State private var showingAddActions = false
    @State private var showingManualAdd = false
    @State private var availableUsers: [User] = []
    @State private var isLoadingUsers = false
    @State private var showingCreateSquad = false
    @State private var showingSquadManagement = false
    @State private var selectedSquad: Squad? = nil

    // Companies
    @State private var companies: [Company] = []
    @State private var isLoadingCompanies = false
    @State private var selectedCompanyId: UUID?

    // Projects assigned to this team
    @State private var projectAssignments: [ProjectTeamAssignment] = []
    @State private var isLoadingProjects = false
    
    init(team: Team) {
        self.team = team
        self._name = State(initialValue: team.name)
        self._description = State(initialValue: team.description ?? "")
        self._selectedCompanyId = State(initialValue: team.companyId)
        // Removed isActive initialization
    }
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var hasChanges: Bool {
        name != team.name ||
        description != (team.description ?? "") ||
        selectedCompanyId != team.companyId ||
        false // Removed isActive comparison
    }
    
    private var teamMembers: [TeamMember] {
        teamManager.teamMembers[team.id] ?? []
    }
    
    private var squads: [Squad] {
        teamManager.squads[team.id] ?? []
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if isEditing {
                    editingForm
                } else {
                    detailView
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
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
                if !isEditing {
                    Button {
                        showingAddActions = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.blue)
                            .font(.title2)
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
        .confirmationDialog("Add team member", isPresented: $showingAddActions, titleVisibility: .visible) {
            Button("Enter manually") { showingManualAdd = true }
            Button("Link existing user") { showingAddMember = true }
            Button("Invite by email") { showingManualAdd = true }
            Button("Cancel", role: .cancel) {}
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
        .sheet(isPresented: $showingManualAdd) {
            CreateAndAddUserSheet(teamId: team.id) { showingManualAdd = false }
        }
        .sheet(isPresented: $showingCreateSquad) {
            CreateSquadSheet(teamId: team.id, teamMembers: teamMembers, availableUsers: availableUsers) {
                showingCreateSquad = false
                Task {
                    await loadSquads()
                }
            }
        }
        .sheet(item: $selectedSquad) { squad in
            SquadManagementSheet(squad: squad, teamMembers: teamMembers, availableUsers: availableUsers) {
                selectedSquad = nil
                showingSquadManagement = false
                Task {
                    await loadSquads()
                }
            }
        }
        .task {
            await loadTeamMembers()
            await loadAvailableUsers()
            await loadProjects()
            await loadSquads()
            await loadCompanies()
        }
    }
    
    // MARK: - Detail View
    private var detailView: some View {
        ScrollView {
            VStack(spacing: 16) {
                teamOverviewCard
                projectsContainer
                squadsContainer
                membersContainer
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Team Overview Card
    private var teamOverviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(team.name)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            if let description = team.description, !description.isEmpty {
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
            }

            // Company assignment summary
            HStack(spacing: 8) {
                Image(systemName: "building.2.crop.circle")
                    .foregroundColor(.orange)
                Text(team.companyName ?? "No company")
                    .font(.subheadline)
                    .foregroundColor(team.companyName == nil ? .secondary : .primary)
                Spacer()
                if isEditing == false {
                    Button("Assign") { isEditing = true }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
            
            HStack(spacing: 24) {
                statView(count: teamMembers.count, label: "Members", color: .blue)
                statView(count: squads.count, label: "Squads", color: .orange)
                statView(count: projectAssignments.count, label: "Projects", color: .green)
            }
            .padding(.top, 8)
        }
        .padding(20)
        .background(Color.blue.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func statView(count: Int, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(count)")
                .font(.title2.weight(.semibold))
                .foregroundColor(color)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Projects Container
    private var projectsContainer: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Assigned Projects")
                    .font(.headline.weight(.semibold))
                
                Spacer()
                
                Button("Manage") {
                    // TODO: Wire to existing project management
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            if isLoadingProjects {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Loading projects...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if projectAssignments.isEmpty {
                Text("No projects assigned")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 20)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(projectAssignments) { assignment in
                        projectCard(assignment)
                    }
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func projectCard(_ assignment: ProjectTeamAssignment) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "building.2.fill")
                .font(.title3)
                .foregroundColor(.green)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(assignment.projectName ?? "Project")
                    .font(.subheadline.weight(.medium))
                
                Text("Since \(assignment.assignedAt, style: .date)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button {
                // TODO: Wire to existing project detail
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    
    // MARK: - Squads Container
    private var squadsContainer: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Squads")
                    .font(.headline.weight(.semibold))
                
                Spacer()
                
                HStack(spacing: 8) {
                    Button("Add Squad") {
                        showingCreateSquad = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            
            if squads.isEmpty {
                Text("No squads created")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(squads) { squad in
                            squadCard(squad)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func squadCard(_ squad: Squad) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(squad.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                
                Spacer()
                
                Text("\(squad.memberCount)")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.15))
                    .clipShape(Capsule())
            }
            
            let squadMembers = teamManager.getSquadMembers(for: squad.id)
            if squadMembers.isEmpty {
                Text("No members")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(height: 60)
            } else {
                VStack(spacing: 8) {
                    ForEach(squadMembers.prefix(3)) { member in
                        if let user = availableUsers.first(where: { $0.id == member.userId }) {
                            HStack(spacing: 8) {
                                AsyncImageView(url: user.fullAvatarUrl, size: 24, cornerRadius: 12)
                                    .overlay(
                                        member.role == .lead ? 
                                        Circle()
                                            .stroke(Color.orange, lineWidth: 2) : nil
                                    )
                                
                                Text(user.displayName)
                                    .font(.caption)
                                    .foregroundColor(member.role == .lead ? .orange : .primary)
                                    .fontWeight(member.role == .lead ? .semibold : .regular)
                                    .lineLimit(1)
                                
                                if member.role == .lead {
                                    Image(systemName: "star.fill")
                                        .font(.caption2)
                                        .foregroundColor(.orange)
                                }
                                
                                Spacer()
                            }
                        }
                    }
                    
                    if squadMembers.count > 3 {
                        Text("+\(squadMembers.count - 3) more")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 200)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            selectedSquad = squad
            showingSquadManagement = true
        }
    }
    
    // MARK: - Members Container
    private var membersContainer: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("All Members")
                    .font(.headline.weight(.semibold))
                
                Spacer()
                
                Button("Add Member") {
                    showingAddMember = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            if teamMembers.isEmpty {
                Text("No members added")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 20)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    ForEach(teamMembers) { member in
                        memberCard(member)
                    }
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func memberCard(_ member: TeamMember) -> some View {
        VStack(spacing: 12) {
            if let user = availableUsers.first(where: { $0.id == member.userId }) {
                AsyncImageView(url: user.fullAvatarUrl, size: 48, cornerRadius: 24)
                    .overlay(
                        Circle()
                            .stroke(member.role == .leader ? Color.orange : Color.blue.opacity(0.3), lineWidth: 2)
                    )
                
                VStack(spacing: 4) {
                    Text(user.displayName)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    
                    HStack(spacing: 4) {
                        if member.role == .leader {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundColor(.orange)
                        }
                        
                        Text(member.role.displayName)
                            .font(.caption)
                            .foregroundColor(member.role == .leader ? .orange : .secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            // TODO: Wire to existing user detail sheet
        }
    }
    
    // MARK: - Editing Form
    private var editingForm: some View {
        ScrollView {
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

            // Company
            VStack(alignment: .leading, spacing: 8) {
                Label("Company", systemImage: "building.2")
                    .font(.headline)
                    .foregroundColor(.primary)

                if isLoadingCompanies {
                    HStack { ProgressView(); Text("Loading companies…").foregroundColor(.secondary) }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                } else if companies.isEmpty {
                    HStack {
                        Text("No companies available")
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Create") {
                            // Hook up to company creation flow if needed
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                } else {
                    Picker("Company", selection: $selectedCompanyId) {
                        Text("None").tag(nil as UUID?)
                        ForEach(companies) { company in
                            Text(company.name).tag(company.id as UUID?)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }
            }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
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
        updatedTeam.companyId = selectedCompanyId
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
            #if DEBUG
            print("Failed to load users: \(error)")
            #endif
            availableUsers = []
        }
        
        isLoadingUsers = false
    }

    private func loadProjects() async {
        isLoadingProjects = true
        do {
            let assignments = try await TeamSupabaseService.shared.fetchProjectsForTeam(teamId: team.id)
            projectAssignments = assignments
        } catch {
            #if DEBUG
            print("Failed to load projects for team: \(error)")
            #endif
            projectAssignments = []
        }
        isLoadingProjects = false
    }
    
    private func loadSquads() async {
        await teamManager.loadSquads(for: team.id)
    }
    
    private func loadCompanies() async {
        isLoadingCompanies = true
        do {
            let list = try await CompanySupabaseService.shared.fetchCompanies()
            companies = list
        } catch {
            companies = []
        }
        isLoadingCompanies = false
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

// MARK: - Create Squad Sheet
private struct CreateSquadSheet: View {
    let teamId: UUID
    let teamMembers: [TeamMember]
    let availableUsers: [User]
    var onDismiss: () -> Void
    
    @State private var squadName: String = ""
    @State private var selectedLeadId: UUID? = nil
    @State private var isSaving = false
    @StateObject private var teamManager = TeamManager.shared
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Squad name field
                VStack(alignment: .leading, spacing: 8) {
                    Text("Squad Name")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    TextField("Enter squad name", text: $squadName)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                }
                
                // Lead selection
                VStack(alignment: .leading, spacing: 8) {
                    Text("Squad Lead (Optional)")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(teamMembers) { member in
                                if let user = availableUsers.first(where: { $0.id == member.userId }) {
                                    Button {
                                        selectedLeadId = selectedLeadId == member.userId ? nil : member.userId
                                    } label: {
                                        HStack(spacing: 12) {
                                            AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(user.displayName)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundColor(.primary)
                                                Text(member.role.displayName)
                                                    .font(.caption2)
                                                    .foregroundColor(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: selectedLeadId == member.userId ? "checkmark.circle.fill" : "circle")
                                                .foregroundColor(selectedLeadId == member.userId ? .green : .secondary)
                                                .font(.title2)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color(.secondarySystemGroupedBackground))
                                        .cornerRadius(10)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 300)
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Create Squad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onDismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create") {
                        createSquad()
                    }
                    .disabled(squadName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
                }
            }
        }
    }
    
    private func createSquad() {
        isSaving = true
        Task {
            let success = await teamManager.createSquad(
                teamId: teamId,
                name: squadName.trimmingCharacters(in: .whitespacesAndNewlines),
                leadId: selectedLeadId
            )
            
            isSaving = false
            
            if success {
                onDismiss()
            }
        }
    }
}

// MARK: - Squad Management Sheet
private struct SquadManagementSheet: View {
    let squad: Squad
    let teamMembers: [TeamMember]
    let availableUsers: [User]
    var onDismiss: () -> Void
    
    @State private var showingAddMember = false
    @State private var showingEditSquad = false
    @State private var showingDeleteAlert = false
    @StateObject private var teamManager = TeamManager.shared
    
    private var squadMembers: [SquadMember] {
        teamManager.getSquadMembers(for: squad.id)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Squad info
                    VStack(alignment: .leading, spacing: 12) {
                        Text(squad.name)
                            .font(.title2.weight(.semibold))
                        
                        if let leadName = squad.leadName {
                            Text("Lead: \(leadName)")
                                .font(.subheadline)
                                .foregroundColor(.orange)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // Squad members
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Squad Members (\(squadMembers.count))")
                                .font(.headline)
                            
                            Spacer()
                            
                            Button {
                                showingAddMember = true
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.green)
                            }
                        }
                        
                        if squadMembers.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "person.3.sequence")
                                    .font(.system(size: 32))
                                    .foregroundColor(.secondary)
                                
                                Text("No members yet")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        } else {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                                ForEach(squadMembers) { member in
                                    if let user = availableUsers.first(where: { $0.id == member.userId }) {
                                        HStack(spacing: 12) {
                                            AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(user.displayName)
                                                    .font(.subheadline.weight(.medium))
                                                Text(member.role.displayName)
                                                    .font(.caption2)
                                                    .foregroundStyle(member.role == .lead ? .orange : .secondary)
                                            }
                                            Spacer()
                                        }
                                        .padding(8)
                                        .background(Color(.tertiarySystemGroupedBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .contextMenu {
                                            Button {
                                                Task {
                                                    await teamManager.removeSquadMember(squadId: squad.id, userId: member.userId)
                                                }
                                            } label: {
                                                Label("Remove", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Manage Squad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        onDismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showingEditSquad = true
                        } label: {
                            Label("Edit Squad", systemImage: "pencil")
                        }
                        
                        Button(role: .destructive) {
                            showingDeleteAlert = true
                        } label: {
                            Label("Delete Squad", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddMember) {
            SquadMemberQuickSelectSheet(squadId: squad.id, teamMembers: teamMembers, availableUsers: availableUsers) {
                showingAddMember = false
            }
        }
        .alert("Delete Squad", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    let success = await teamManager.deleteSquad(id: squad.id, teamId: squad.teamId)
                    if success {
                        onDismiss()
                    }
                }
            }
        } message: {
            Text("Are you sure you want to delete this squad? This action cannot be undone.")
        }
    }
}

// MARK: - Squad Member Quick Select Sheet
private struct SquadMemberQuickSelectSheet: View {
    let squadId: UUID
    let teamMembers: [TeamMember]
    let availableUsers: [User]
    var onDismiss: () -> Void
    
    @State private var selectedIds: Set<UUID> = []
    @State private var defaultRole: SquadRole = .member
    @State private var isSaving = false
    @StateObject private var teamManager = TeamManager.shared
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Role picker
                HStack {
                    Picker("Role", selection: $defaultRole) {
                        ForEach(SquadRole.allCases, id: \.self) { role in
                            Text(role.displayName).tag(role)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding()
                }
                
                // List of team members
                List {
                    ForEach(teamMembers) { member in
                        if let user = availableUsers.first(where: { $0.id == member.userId }) {
                            Button {
                                if selectedIds.contains(member.userId) {
                                    selectedIds.remove(member.userId)
                                } else {
                                    selectedIds.insert(member.userId)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImageView(url: user.fullAvatarUrl, size: 36, cornerRadius: 18)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(user.displayName)
                                            .font(.subheadline.weight(.medium))
                                        Text(member.role.displayName)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: selectedIds.contains(member.userId) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedIds.contains(member.userId) ? .green : .secondary)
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
            .navigationTitle("Add to Squad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { onDismiss() }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add (\(selectedIds.count))") {
                        save()
                    }
                    .disabled(selectedIds.isEmpty || isSaving)
                }
            }
        }
    }
    
    private func save() {
        isSaving = true
        Task {
            for userId in selectedIds {
                _ = await teamManager.addSquadMember(squadId: squadId, userId: userId, role: defaultRole)
            }
            isSaving = false
            onDismiss()
        }
    }
} 

// MARK: - Create And Add User Sheet
private struct CreateAndAddUserSheet: View {
    let teamId: UUID
    var onDismiss: () -> Void
    
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var role: TeamRole = .member
    @State private var isSaving = false
    @State private var errorMessage: String?
    
    @StateObject private var userManager = UserManagementService.shared
    @StateObject private var teamManager = TeamManager.shared
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("User Info")) {
                    TextField("First name", text: $firstName)
                    TextField("Last name", text: $lastName)
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                Section(header: Text("Team Role")) {
                    Picker("Role", selection: $role) {
                        ForEach(TeamRole.allCases, id: \.self) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
                if let error = errorMessage {
                    Section { Text(error).foregroundColor(.red) }
                }
            }
            .navigationTitle("Add Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving { ProgressView() } else { Text("Create & Add") }
                    }
                    .disabled(!isValid || isSaving)
                }
            }
        }
    }
    
    private var isValid: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty &&
        email.contains("@") && email.contains(".")
    }
    
    private func save() async {
        isSaving = true
        errorMessage = nil
        do {
            let newUser = try await userManager.createUser(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                role: .user
            )
            _ = await teamManager.addTeamMember(teamId: teamId, userId: newUser.id, role: role)
            isSaving = false
            onDismiss()
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
        }
    }
}
