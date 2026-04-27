import Foundation

@MainActor
class TeamManager: ObservableObject {
    static let shared = TeamManager()

    @Published var teams: [Team] = []
    @Published var teamMembers: [UUID: [TeamMember]] = [:]
    @Published var projectTeams: [UUID: [ProjectTeamAssignment]] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingError = false
    @Published var searchText = ""
    @Published var includeInactive = false

    private let teamService = TeamSupabaseService.shared
    private let authManager = AuthManager.shared

    private init() {}

    // MARK: - Team Management

    func loadTeams() async {
        isLoading = true
        errorMessage = nil

        do {
            var fetched: [Team] = []
            if let userId = authManager.currentUser?.id {
                fetched = try await teamService.fetchTeamsFromView(createdBy: userId)
            }
            if fetched.isEmpty { fetched = try await teamService.fetchTeamsFromView() }
            if fetched.isEmpty { fetched = try await teamService.fetchTeams() }

            if !fetched.isEmpty || teams.isEmpty { teams = fetched }
            for team in teams { Task { await self.loadTeamMembers(for: team.id) } }
        } catch {
            if let urlError = error as? URLError, urlError.code == .cancelled { }
            else { errorMessage = error.localizedDescription; showingError = true }
        }

        isLoading = false
    }

    func searchTeams() async {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            await loadTeams(); return
        }
        isLoading = true; errorMessage = nil
        do { teams = try await teamService.searchTeams(query: searchText.trimmingCharacters(in: .whitespacesAndNewlines)) }
        catch { errorMessage = error.localizedDescription; showingError = true }
        isLoading = false
    }

    func createTeamInstant(companyId: UUID) async -> Team? {
        guard authManager.currentUser != nil else { errorMessage = "User not authenticated"; showingError = true; return nil }
        var name = "New Team"; var n = 1
        while !isTeamNameUnique(name) { n += 1; name = "New Team \(n)" }
        let team = Team(name: name, createdBy: authManager.currentUser!.id, companyId: companyId, companyName: nil)
        let ok = await createTeam(team)
        return ok ? teams.first { $0.name == name } : nil
    }

    func createTeam(_ team: Team) async -> Bool {
        guard let currentUser = authManager.currentUser else { errorMessage = "User not authenticated"; showingError = true; return false }
        isLoading = true; errorMessage = nil
        do {
            let newTeam = Team(id: team.id, name: team.name, description: team.description, createdBy: currentUser.id, companyId: team.companyId, companyName: team.companyName)
            try await teamService.createTeam(newTeam)
            try await teamService.addTeamMember(TeamMember(teamId: newTeam.id, userId: currentUser.id, role: .leader))
            await loadTeams()
            return true
        } catch { errorMessage = error.localizedDescription; showingError = true; isLoading = false; return false }
    }

    func updateTeam(_ team: Team) async -> Bool {
        isLoading = true; errorMessage = nil
        do {
            try await teamService.updateTeam(team)
            if let i = teams.firstIndex(where: { $0.id == team.id }) { var u = teams; u[i] = team; teams = u }
            isLoading = false; return true
        } catch { errorMessage = error.localizedDescription; showingError = true; isLoading = false; return false }
    }

    func deleteTeam(id: UUID, hardDelete: Bool = false) async -> Bool {
        isLoading = true; errorMessage = nil
        do { try await teamService.deleteTeam(id: id); await loadTeams(); return true }
        catch { errorMessage = error.localizedDescription; showingError = true; isLoading = false; return false }
    }

    func refreshTeams() async { await loadTeams() }

    // MARK: - Team Members

    func loadTeamMembers(for teamId: UUID) async {
        do {
            let members = try await teamService.fetchTeamMembers(for: teamId)
            teamMembers[teamId] = members
            if let i = teams.firstIndex(where: { $0.id == teamId }) { teams[i].memberCount = members.count }
        } catch { errorMessage = error.localizedDescription; showingError = true }
    }

    func addTeamMember(teamId: UUID, userId: UUID, role: TeamRole = .member) async -> Bool {
        do {
            try await teamService.addTeamMember(TeamMember(teamId: teamId, userId: userId, role: role))
            await loadTeamMembers(for: teamId); await loadTeams(); return true
        } catch { errorMessage = error.localizedDescription; showingError = true; return false }
    }

    func removeTeamMember(teamId: UUID, userId: UUID) async -> Bool {
        do {
            let members = teamMembers[teamId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else { errorMessage = "Team member not found"; showingError = true; return false }
            try await teamService.removeTeamMember(memberId: member.id)
            await loadTeamMembers(for: teamId); await loadTeams(); return true
        } catch { errorMessage = error.localizedDescription; showingError = true; return false }
    }

    func updateTeamMemberRole(teamId: UUID, userId: UUID, role: TeamRole) async -> Bool {
        do {
            let members = teamMembers[teamId] ?? []
            guard let member = members.first(where: { $0.userId == userId }) else { errorMessage = "Team member not found"; showingError = true; return false }
            try await teamService.updateTeamMemberRole(memberId: member.id, newRole: role)
            await loadTeamMembers(for: teamId); return true
        } catch { errorMessage = error.localizedDescription; showingError = true; return false }
    }

    func fetchTeamMemberships(for userId: UUID) async -> [TeamMember] {
        (try? await teamService.fetchTeamMembershipsForUser(userId: userId)) ?? []
    }

    func removeUser(_ userId: UUID, fromTeam teamId: UUID) async -> Bool {
        do {
            let memberships = try await teamService.fetchTeamMembershipsForUser(userId: userId)
            guard let m = memberships.first(where: { $0.teamId == teamId }) else { return false }
            try await teamService.removeTeamMember(memberId: m.id)
            await loadTeamMembers(for: teamId); await loadTeams(); return true
        } catch { return false }
    }

    // MARK: - Project Teams

    func loadProjectTeams(for projectId: UUID) async {
        do { projectTeams[projectId] = try await teamService.fetchTeamsForProject(projectId: projectId) }
        catch { errorMessage = error.localizedDescription; showingError = true }
    }

    func assignTeamToProject(teamId: UUID, projectId: UUID) async -> Bool {
        guard let currentUser = authManager.currentUser else { errorMessage = "User not authenticated"; showingError = true; return false }
        do {
            try await teamService.assignTeamToProject(ProjectTeamAssignment(projectId: projectId, teamId: teamId, assignedBy: currentUser.id))
            await loadProjectTeams(for: projectId); return true
        } catch { errorMessage = error.localizedDescription; showingError = true; return false }
    }

    func removeTeamFromProject(teamId: UUID, projectId: UUID) async -> Bool {
        do {
            guard let assignment = (projectTeams[projectId] ?? []).first(where: { $0.teamId == teamId }) else { errorMessage = "Team assignment not found"; showingError = true; return false }
            try await teamService.removeTeamFromProject(assignmentId: assignment.id)
            await loadProjectTeams(for: projectId); return true
        } catch { errorMessage = error.localizedDescription; showingError = true; return false }
    }

    // MARK: - Computed Properties

    var filteredTeams: [Team] {
        guard !searchText.isEmpty else { return teams }
        return teams.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.description?.localizedCaseInsensitiveContains(searchText) == true ||
            $0.createdByName?.localizedCaseInsensitiveContains(searchText) == true
        }
    }

    var activeTeamsCount: Int { teams.count }
    func getTeamMembers(for teamId: UUID) -> [TeamMember] { teamMembers[teamId] ?? [] }
    func getProjectTeams(for projectId: UUID) -> [ProjectTeamAssignment] { projectTeams[projectId] ?? [] }
    func getTeam(by id: UUID) -> Team? { teams.first { $0.id == id } }
    var canManageTeams: Bool { authManager.currentUser?.role == .developer }

    func isTeamLeader(of teamId: UUID) -> Bool {
        guard let uid = authManager.currentUser?.id else { return false }
        return getTeamMembers(for: teamId).contains { $0.userId == uid && $0.role == .leader }
    }

    func isTeamMember(of teamId: UUID) -> Bool {
        guard let uid = authManager.currentUser?.id else { return false }
        return getTeamMembers(for: teamId).contains { $0.userId == uid }
    }

    func clearError() { errorMessage = nil; showingError = false }

    func isTeamNameUnique(_ name: String, excludingId: UUID? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !teams.contains { ($0.id != excludingId) && $0.name.lowercased() == trimmed }
    }

    func fetchAllTeams() async throws -> [Team] {
        try await teamService.fetchTeams()
    }
}
