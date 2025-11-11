import Foundation
import SwiftUI

@MainActor
class TeamManager: ObservableObject {
    static let shared = TeamManager()
    
    @Published var teams: [Team] = []
    @Published var teamMembers: [UUID: [TeamMember]] = [:] // teamId -> members
    @Published var projectTeams: [UUID: [ProjectTeamAssignment]] = [:] // projectId -> team assignments
    @Published var squads: [UUID: [Squad]] = [:] // teamId -> squads
    @Published var squadMembers: [UUID: [SquadMember]] = [:] // squadId -> members
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingError = false
    @Published var searchText = ""
    @Published var includeInactive = false
    
    private let teamService = TeamSupabaseService.shared
    private let authManager = AuthManager.shared
    
    private init() {}
    
    // MARK: - Team Management
    
    /// Load all teams
    func loadTeams() async {
        print("🔍 TeamManager: Starting loadTeams")
        isLoading = true
        errorMessage = nil
        
        do {
            print("🔍 TeamManager: Calling teamService.fetchTeams")
            let fetchedTeams = try await teamService.fetchTeams()
            print("✅ TeamManager: Successfully fetched \(fetchedTeams.count) teams")
            teams = fetchedTeams

            // Kick off loading member counts for each team asynchronously
            for team in teams {
                Task {
                    await self.loadTeamMembers(for: team.id)
                }
            }
        } catch {
            // Treat network cancellation (-999) as a benign event
            if let urlError = error as? URLError, urlError.code == .cancelled {
                print("ℹ️ TeamManager: fetchTeams request was cancelled – ignoring")
            } else {
                print("❌ TeamManager: Error loading teams: \(error)")
                print("❌ TeamManager: Error type: \(type(of: error))")
                print("❌ TeamManager: Error description: \(error.localizedDescription)")

                errorMessage = error.localizedDescription
                showingError = true
            }
        }
        
        isLoading = false
        print("🔍 TeamManager: Finished loadTeams. Final teams count: \(teams.count)")
    }
    
    /// Search teams
    func searchTeams() async {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            await loadTeams()
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let searchResults = try await teamService.searchTeams(query: searchText.trimmingCharacters(in: .whitespacesAndNewlines))
            teams = searchResults
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
    }
    
    /// Create a new team
    func createTeam(_ team: Team) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            var newTeam = team
            newTeam = Team(
                id: newTeam.id,
                name: newTeam.name,
                description: newTeam.description,
                createdBy: currentUser.id
            )
            
            try await teamService.createTeam(newTeam)
            
            // Add the creator as team leader
            let teamMember = TeamMember(
                teamId: newTeam.id,
                userId: currentUser.id,
                role: .leader
            )
            try await teamService.addTeamMember(teamMember)
            
            await loadTeams() // Refresh the list
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }
    
    /// Update an existing team
    func updateTeam(_ team: Team) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            try await teamService.updateTeam(team)
            await loadTeams() // Refresh the list
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }
    
    /// Delete a team
    func deleteTeam(id: UUID, hardDelete: Bool = false) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            try await teamService.deleteTeam(id: id)
            await loadTeams() // Refresh the list
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }
    
    /// Toggle team active status (removed since teams no longer have active/inactive status)
    func toggleTeamStatus(id: UUID) async -> Bool {
        // This functionality has been removed since teams no longer have active/inactive status
        return true
    }
    
    /// Refresh teams
    func refreshTeams() async {
        await loadTeams()
    }
    
    // MARK: - Team Member Management
    
    /// Load team members for a specific team
    func loadTeamMembers(for teamId: UUID) async {
        print("🔍 TeamManager: Loading members for team: \(teamId)")
        
        do {
            let members = try await teamService.fetchTeamMembers(for: teamId)
            teamMembers[teamId] = members
            // Update memberCount in teams array
            if let index = teams.firstIndex(where: { $0.id == teamId }) {
                teams[index].memberCount = members.count
            }
            print("✅ TeamManager: Loaded \(members.count) members for team: \(teamId)")
        } catch {
            print("❌ TeamManager: Error loading team members: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Add a user to a team
    func addTeamMember(teamId: UUID, userId: UUID, role: TeamRole = .member) async -> Bool {
        print("🔍 TeamManager: Adding user \(userId) to team \(teamId)")
        
        do {
            let teamMember = TeamMember(
                teamId: teamId,
                userId: userId,
                role: role
            )
            try await teamService.addTeamMember(teamMember)
            
            // Refresh team members
            await loadTeamMembers(for: teamId)
            
            // Refresh teams to update member counts
            await loadTeams()
            
            return true
        } catch {
            print("❌ TeamManager: Error adding team member: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Remove a user from a team
    func removeTeamMember(teamId: UUID, userId: UUID) async -> Bool {
        print("🔍 TeamManager: Removing user \(userId) from team \(teamId)")
        
        do {
            // Find the team member to get the memberId
            let members = teamMembers[teamId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else {
                errorMessage = "Team member not found"
                showingError = true
                return false
            }
            
            try await teamService.removeTeamMember(memberId: member.id)
            
            // Refresh team members
            await loadTeamMembers(for: teamId)
            
            // Refresh teams to update member counts
            await loadTeams()
            
            return true
        } catch {
            print("❌ TeamManager: Error removing team member: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Update team member role
    func updateTeamMemberRole(teamId: UUID, userId: UUID, role: TeamRole) async -> Bool {
        print("🔍 TeamManager: Updating user \(userId) role to \(role.rawValue)")
        
        do {
            // Find the team member to get the memberId
            let members = teamMembers[teamId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else {
                errorMessage = "Team member not found"
                showingError = true
                return false
            }
            
            try await teamService.updateTeamMemberRole(memberId: member.id, newRole: role)
            
            // Refresh team members
            await loadTeamMembers(for: teamId)
            
            return true
        } catch {
            print("❌ TeamManager: Error updating team member role: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }

    /// Fetch memberships for a user (across all teams)
    func fetchTeamMemberships(for userId: UUID) async -> [TeamMember] {
        do {
            let memberships = try await teamService.fetchTeamMembershipsForUser(userId: userId)
            return memberships
        } catch {
            print("❌ TeamManager: Error fetching memberships for user: \(error)")
            return []
        }
    }

    /// Remove a user from a specific team (without requiring cached members)
    func removeUser(_ userId: UUID, fromTeam teamId: UUID) async -> Bool {
        do {
            let memberships = try await teamService.fetchTeamMembershipsForUser(userId: userId)
            guard let membership = memberships.first(where: { $0.teamId == teamId }) else { return false }
            try await teamService.removeTeamMember(memberId: membership.id)
            await loadTeamMembers(for: teamId)
            await loadTeams()
            return true
        } catch {
            print("❌ TeamManager: Error removing user from team: \(error)")
            return false
        }
    }
    
    // MARK: - Project Team Management
    
    /// Load teams assigned to a project
    func loadProjectTeams(for projectId: UUID) async {
        print("🔍 TeamManager: Loading teams for project: \(projectId)")
        
        do {
            let assignments = try await teamService.fetchTeamsForProject(projectId: projectId)
            projectTeams[projectId] = assignments
            print("✅ TeamManager: Loaded \(assignments.count) team assignments for project: \(projectId)")
        } catch {
            print("❌ TeamManager: Error loading project teams: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Assign a team to a project
    func assignTeamToProject(teamId: UUID, projectId: UUID) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        print("🔍 TeamManager: Assigning team \(teamId) to project \(projectId)")
        
        do {
            let assignment = ProjectTeamAssignment(
                projectId: projectId,
                teamId: teamId,
                assignedBy: currentUser.id
            )
            try await teamService.assignTeamToProject(assignment)
            
            // Refresh project teams
            await loadProjectTeams(for: projectId)
            
            return true
        } catch {
            print("❌ TeamManager: Error assigning team to project: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Remove team assignment from project
    func removeTeamFromProject(teamId: UUID, projectId: UUID) async -> Bool {
        print("🔍 TeamManager: Removing team \(teamId) from project \(projectId)")
        
        do {
            // Find the assignment to get the assignmentId
            let assignments = projectTeams[projectId] ?? []
            guard let assignment = assignments.first(where: { $0.teamId == teamId }) else {
                errorMessage = "Team assignment not found"
                showingError = true
                return false
            }
            
            try await teamService.removeTeamFromProject(assignmentId: assignment.id)
            
            // Refresh project teams
            await loadProjectTeams(for: projectId)
            
            return true
        } catch {
            print("❌ TeamManager: Error removing team from project: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    // MARK: - Computed Properties
    
    /// Get filtered teams based on search text
    var filteredTeams: [Team] {
        if searchText.isEmpty {
            return teams
        }
        
        return teams.filter { team in
            team.name.localizedCaseInsensitiveContains(searchText) ||
            team.description?.localizedCaseInsensitiveContains(searchText) == true ||
            team.createdByName?.localizedCaseInsensitiveContains(searchText) == true
        }
    }
    
    /// Get active teams count
    var activeTeamsCount: Int {
        teams.count
    }
    
    /// Get inactive teams count
    var inactiveTeamsCount: Int {
        0 // No inactive teams since we removed isActive
    }
    
    /// Get team members for a specific team
    func getTeamMembers(for teamId: UUID) -> [TeamMember] {
        return teamMembers[teamId] ?? []
    }
    
    /// Get project team assignments for a specific project
    func getProjectTeams(for projectId: UUID) -> [ProjectTeamAssignment] {
        return projectTeams[projectId] ?? []
    }
    
    /// Get team by ID
    func getTeam(by id: UUID) -> Team? {
        teams.first { $0.id == id }
    }
    
    /// Check if current user can manage teams (admin only)
    var canManageTeams: Bool {
        let role = authManager.currentUser?.role
        return role == .developer
    }
    
    /// Check if current user is team leader of a specific team
    func isTeamLeader(of teamId: UUID) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        let members = getTeamMembers(for: teamId)
        return members.contains { member in
            member.userId == currentUser.id && member.role == .leader
        }
    }
    
    /// Check if current user is member of a specific team
    func isTeamMember(of teamId: UUID) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        let members = getTeamMembers(for: teamId)
        return members.contains { member in
            member.userId == currentUser.id
        }
    }
    
    // MARK: - Helper Methods
    
    /// Clear error state
    func clearError() {
        errorMessage = nil
        showingError = false
    }
    
    /// Check if team name is unique
    func isTeamNameUnique(_ name: String, excludingId: UUID? = nil) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        return !teams.contains { team in
            if let excludingId = excludingId, team.id == excludingId {
                return false // Exclude current team when editing
            }
            return team.name.lowercased() == trimmedName
        }
    }
    
    // MARK: - Team Fetching
    
    /// Fetch all teams without any filters
    func fetchAllTeams() async throws -> [Team] {
        print("🔍 TeamManager: Fetching all teams without filters")
        
        do {
            let teams = try await teamService.fetchTeams()
            print("✅ TeamManager: Successfully fetched \(teams.count) teams")
            return teams
        } catch {
            print("❌ TeamManager: Error fetching all teams: \(error)")
            throw error
        }
    }
    
    // MARK: - Squad Management
    
    /// Load squads for a specific team
    func loadSquads(for teamId: UUID) async {
        print("🔍 TeamManager: Loading squads for team: \(teamId)")
        
        do {
            let teamSquads = try await teamService.fetchSquads(for: teamId)
            squads[teamId] = teamSquads
            
            // Load members for each squad
            for squad in teamSquads {
                Task {
                    await loadSquadMembers(for: squad.id)
                }
            }
            
            print("✅ TeamManager: Loaded \(teamSquads.count) squads for team: \(teamId)")
        } catch {
            print("❌ TeamManager: Error loading squads: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Create a new squad
    func createSquad(teamId: UUID, name: String, leadId: UUID? = nil) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        print("🔍 TeamManager: Creating squad: \(name)")
        
        do {
            let squad = Squad(
                teamId: teamId,
                name: name,
                leadId: leadId,
                createdBy: currentUser.id
            )
            
            try await teamService.createSquad(squad)
            
            // If there's a lead, add them as a squad member
            if let leadId = leadId {
                let leadMember = SquadMember(
                    squadId: squad.id,
                    userId: leadId,
                    role: .lead
                )
                try await teamService.addSquadMember(leadMember)
            }
            
            // Refresh squads
            await loadSquads(for: teamId)
            
            return true
        } catch {
            print("❌ TeamManager: Error creating squad: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Update an existing squad
    func updateSquad(_ squad: Squad) async -> Bool {
        print("🔍 TeamManager: Updating squad: \(squad.name)")
        
        do {
            try await teamService.updateSquad(squad)
            
            // Refresh squads
            await loadSquads(for: squad.teamId)
            
            return true
        } catch {
            print("❌ TeamManager: Error updating squad: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Delete a squad
    func deleteSquad(id: UUID, teamId: UUID) async -> Bool {
        print("🔍 TeamManager: Deleting squad: \(id)")
        
        do {
            try await teamService.deleteSquad(id: id)
            
            // Refresh squads
            await loadSquads(for: teamId)
            
            return true
        } catch {
            print("❌ TeamManager: Error deleting squad: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    // MARK: - Squad Member Management
    
    /// Load squad members for a specific squad
    func loadSquadMembers(for squadId: UUID) async {
        print("🔍 TeamManager: Loading members for squad: \(squadId)")
        
        do {
            let members = try await teamService.fetchSquadMembers(for: squadId)
            squadMembers[squadId] = members
            
            // Update member count in squads array
            for teamId in squads.keys {
                if let squadIndex = squads[teamId]?.firstIndex(where: { $0.id == squadId }) {
                    squads[teamId]?[squadIndex].memberCount = members.count
                }
            }
            
            print("✅ TeamManager: Loaded \(members.count) members for squad: \(squadId)")
        } catch {
            print("❌ TeamManager: Error loading squad members: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Add a user to a squad
    func addSquadMember(squadId: UUID, userId: UUID, role: SquadRole = .member) async -> Bool {
        print("🔍 TeamManager: Adding user \(userId) to squad \(squadId)")
        
        do {
            let squadMember = SquadMember(
                squadId: squadId,
                userId: userId,
                role: role
            )
            try await teamService.addSquadMember(squadMember)
            
            // Refresh squad members
            await loadSquadMembers(for: squadId)
            
            return true
        } catch {
            print("❌ TeamManager: Error adding squad member: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Remove a user from a squad
    func removeSquadMember(squadId: UUID, userId: UUID) async -> Bool {
        print("🔍 TeamManager: Removing user \(userId) from squad \(squadId)")
        
        do {
            // Find the squad member to get the memberId
            let members = squadMembers[squadId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else {
                errorMessage = "Squad member not found"
                showingError = true
                return false
            }
            
            try await teamService.removeSquadMember(memberId: member.id)
            
            // Refresh squad members
            await loadSquadMembers(for: squadId)
            
            return true
        } catch {
            print("❌ TeamManager: Error removing squad member: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Update squad member role
    func updateSquadMemberRole(squadId: UUID, userId: UUID, role: SquadRole) async -> Bool {
        print("🔍 TeamManager: Updating user \(userId) role to \(role.rawValue)")
        
        do {
            // Find the squad member to get the memberId
            let members = squadMembers[squadId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else {
                errorMessage = "Squad member not found"
                showingError = true
                return false
            }
            
            try await teamService.updateSquadMemberRole(memberId: member.id, newRole: role)
            
            // Refresh squad members
            await loadSquadMembers(for: squadId)
            
            return true
        } catch {
            print("❌ TeamManager: Error updating squad member role: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
    }
    
    /// Get squads for a specific team
    func getSquads(for teamId: UUID) -> [Squad] {
        return squads[teamId] ?? []
    }
    
    /// Get squad members for a specific squad
    func getSquadMembers(for squadId: UUID) -> [SquadMember] {
        return squadMembers[squadId] ?? []
    }
    
    /// Get squad by ID
    func getSquad(by id: UUID) -> Squad? {
        for squads in squads.values {
            if let squad = squads.first(where: { $0.id == id }) {
                return squad
            }
        }
        return nil
    }
    
    /// Check if current user is squad lead of a specific squad
    func isSquadLead(of squadId: UUID) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        let members = getSquadMembers(for: squadId)
        return members.contains { member in
            member.userId == currentUser.id && member.role == .lead
        }
    }
    
    /// Check if current user is member of a specific squad
    func isSquadMember(of squadId: UUID) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        let members = getSquadMembers(for: squadId)
        return members.contains { member in
            member.userId == currentUser.id
        }
    }
} 