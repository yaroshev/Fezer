import SwiftUI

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
    @State private var selectedMembers: [UUID: TeamRole] = [:] // userId -> role
    @State private var selectedProjects: Set<UUID> = [] // projectIds
    @State private var showingAddMember = false
    @State private var showingAddProject = false
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var isNameUnique: Bool {
        teamManager.isTeamNameUnique(name)
    }
    
    private var selectedUsers: [User] {
        availableUsers.filter { selectedMembers.keys.contains($0.id) }
    }
    
    private var assignedProjects: [Project] {
        availableProjects.filter { selectedProjects.contains($0.id) }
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
                        
                        Text("Organize your workforce into efficient teams")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                    
                    // Form
                    VStack(spacing: 24) {
                        // Team Name
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Team Name", systemImage: "person.3")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            TextField("Enter team name", text: $name)
                                .textFieldStyle(CustomTextFieldStyle())
                            
                            if !name.isEmpty && !isNameUnique {
                                Text("A team with this name already exists")
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                        }
                        
                        // Description
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Description", systemImage: "text.alignleft")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            TextField("Enter team description (optional)", text: $description, axis: .vertical)
                                .textFieldStyle(CustomTextFieldStyle())
                                .lineLimit(3...6)
                        }
                        
                        // Team Members Section
                        teamMembersSection
                        
                        // Project Assignment Section
                        projectAssignmentSection
                    }
                    .padding(.horizontal, 20)
                    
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
            .task {
                await loadData()
            }
        }
    }
    
    // MARK: - Team Members Section
    private var teamMembersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Team Members", systemImage: "person.2")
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
                        if let role = selectedMembers[user.id] {
                            selectedMemberRow(user: user, role: role)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Project Assignment Section
    private var projectAssignmentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Project Assignments", systemImage: "building.2")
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
    private func selectedMemberRow(user: User, role: TeamRole) -> some View {
        HStack(spacing: 12) {
            // User Avatar
            RoundedRectangle(cornerRadius: 8)
                .fill(role == .leader ? Color.orange : Color.blue)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: role == .leader ? "star.fill" : "person.fill")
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
                    Text(role.displayName)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(role == .leader ? Color.orange : Color.blue)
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
            
            // Role Toggle & Remove
            Menu {
                Button {
                    selectedMembers[user.id] = .leader
                } label: {
                    Label("Make Leader", systemImage: "star.fill")
                }
                .disabled(role == .leader)
                
                Button {
                    selectedMembers[user.id] = .member
                } label: {
                    Label("Make Member", systemImage: "person.fill")
                }
                .disabled(role == .member)
                
                Divider()
                
                Button(role: .destructive) {
                    selectedMembers.removeValue(forKey: user.id)
                } label: {
                    Label("Remove", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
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
                    ForEach(availableUsers.filter { !selectedMembers.keys.contains($0.id) }) { user in
                        Button {
                            selectedMembers[user.id] = .member
                            showingAddMember = false
                        } label: {
                            HStack(spacing: 12) {
                                // User Avatar
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Text(String(user.displayName.prefix(1)).uppercased())
                                            .foregroundColor(.white)
                                            .font(.headline)
                                    )
                                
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
                                
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(.green)
                                    .font(.title2)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Add Team Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        showingAddMember = false
                    }
                }
            }
        }
    }
    
    // MARK: - Add Project Sheet
    private var addProjectSheet: some View {
        NavigationView {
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
                    ForEach(availableProjects.filter { !selectedProjects.contains($0.id) }) { project in
                        Button {
                            selectedProjects.insert(project.id)
                            showingAddProject = false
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
                                
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(.blue)
                                    .font(.title2)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Assign to Projects")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        showingAddProject = false
                    }
                }
            }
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
            createdBy: UUID() // This will be overridden in TeamManager
        )
        
        let success = await teamManager.createTeam(team)
        
        if success {
            // Add selected members to the team
            for (userId, role) in selectedMembers {
                let _ = await teamManager.addTeamMember(teamId: team.id, userId: userId, role: role)
            }
            
            // Assign team to selected projects
            for projectId in selectedProjects {
                let _ = await teamManager.assignTeamToProject(teamId: team.id, projectId: projectId)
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
}

// CustomTextFieldStyle is already defined in CreateProjectView.swift

#Preview {
    CreateTeamView()
} 
