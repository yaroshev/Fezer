import Foundation

final class TeamSupabaseService {
    static let shared = TeamSupabaseService()

    private init() {}

    // MARK: - Team Management (V2: api.object type='team')

    func fetchTeamsFromView(for companyId: UUID? = nil, createdBy: UUID? = nil) async throws -> [Team] {
        let objects = try await Store.shared.objects(type: .team, excludeArchived: false, limit: 1000)
            .filter { obj in
                let matchesCompany = companyId.map { obj.orgId == $0 } ?? true
                let matchesCreator = createdBy.map { obj.createdBy == $0 } ?? true
                return matchesCompany && matchesCreator
            }
            .sorted { $0.createdAt > $1.createdAt }

        var teams: [Team] = []
        for obj in objects {
            guard let creator = obj.createdBy else { continue }
            let memberCount = try await fetchMemberCount(teamId: obj.id)
            teams.append(Team(
                id: obj.id,
                name: obj.name,
                description: obj.meta.string("description"),
                createdAt: obj.createdAt,
                createdBy: creator,
                updatedAt: obj.updatedAt,
                companyId: obj.orgId,
                memberCount: memberCount
            ))
        }
        return teams
    }

    func fetchTeams(for companyId: UUID? = nil) async throws -> [Team] {
        return try await fetchTeamsFromView(for: companyId)
    }

    func searchTeams(query: String) async throws -> [Team] {
        let teams = try await fetchTeamsFromView()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return teams.filter { $0.name.lowercased().contains(q) }
    }

    func createTeam(_ team: Team) async throws {
        let orgId = try await resolveOrgId(companyId: team.companyId)
        let obj = Obj(
            id: team.id, orgId: orgId, type: .team,
            name: team.name,
            meta: .compact(["description": .from(team.description)]),
            createdBy: team.createdBy, createdAt: team.createdAt
        )
        try await Store.shared.insert(obj)
    }

    func updateTeam(_ team: Team) async throws {
        guard var existing = try await Store.shared.object(id: team.id) else {
            throw NSError(domain: "TeamService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Team not found"])
        }
        existing.name = team.name
        existing.meta = .compact(["description": .from(team.description)])
        try await Store.shared.update(existing)
    }

    func deleteTeam(id: UUID) async throws {
        try await Store.shared.delete(objectId: id)
    }

    // MARK: - Team Member Management (V2: api.relationship predicate='member_of')

    func fetchTeamMembers(for teamId: UUID) async throws -> [TeamMember] {
        let rels = try await Store.shared.edges(
            targetId: teamId,
            predicate: .memberOf,
            activeOnly: true
        ).sorted { $0.validFrom < $1.validFrom }

        var members: [TeamMember] = []
        for edge in rels {
            let role = edge.meta.string("role").flatMap(TeamRole.init(rawValue:)) ?? .member
            var member = TeamMember(id: edge.id, teamId: teamId, userId: edge.subjectId, role: role, joinedAt: edge.validFrom)

            if let userInfo = try? await Store.shared.lookupUser(edge.subjectId) {
                member.firstName = userInfo.firstName
                member.lastName = userInfo.lastName
                member.email = userInfo.email
                member.userRole = userInfo.role
                member.avatarUrl = userInfo.avatarUrl
            }
            members.append(member)
        }
        return members
    }

    func addTeamMember(_ member: TeamMember) async throws {
        let orgId = try await resolveOrgIdForObject(member.teamId)
        let edge = Edge(
            id: member.id,
            subjectId: member.userId,
            predicate: .memberOf,
            targetId: member.teamId,
            orgId: orgId,
            createdBy: member.userId,
            validFrom: member.joinedAt,
            meta: .compact(["role": .string(member.role.rawValue)])
        )
        try await Store.shared.insert(edge)
    }

    func updateTeamMemberRole(memberId: UUID, newRole: TeamRole) async throws {
        try await Store.shared.updateEdgeMeta(memberId, meta: ["role": .string(newRole.rawValue)])
    }

    func removeTeamMember(memberId: UUID) async throws {
        try await Store.shared.close(memberId)
    }

    func fetchTeamMembershipsForUser(userId: UUID) async throws -> [TeamMember] {
        let rels = try await Store.shared.edges(
            subjectId: userId,
            predicate: .memberOf,
            activeOnly: true
        ).sorted { $0.validFrom < $1.validFrom }
        return rels.map { edge in
            let role = edge.meta.string("role").flatMap(TeamRole.init(rawValue:)) ?? .member
            return TeamMember(
                id: edge.id,
                teamId: edge.targetId,
                userId: userId,
                role: role,
                joinedAt: edge.validFrom
            )
        }
    }

    // MARK: - Project Team Management (V2: api.relationship predicate='assigned_to_project')

    func assignTeamToProject(_ assignment: ProjectTeamAssignment) async throws {
        let orgId = try await resolveOrgIdForObject(assignment.teamId)
        let edge = Edge(
            id: assignment.id,
            subjectId: assignment.teamId,
            predicate: .assignedToProject,
            targetId: assignment.projectId,
            orgId: orgId,
            createdBy: assignment.assignedBy,
            validFrom: assignment.assignedAt
        )
        try await Store.shared.insert(edge)
    }

    func removeTeamFromProject(assignmentId: UUID) async throws {
        try await Store.shared.close(assignmentId)
    }

    func fetchTeamsForProject(projectId: UUID) async throws -> [ProjectTeamAssignment] {
        let rels = try await Store.shared.edges(
            targetId: projectId,
            predicate: .assignedToProject,
            activeOnly: true
        ).sorted { $0.validFrom > $1.validFrom }

        var assignments: [ProjectTeamAssignment] = []
        for edge in rels {
            // Same predicate is used for tools/supplies assigned to a job (`ToolService.fetch(for:)`).
            // Only rows whose subject is `api.object.type = team` are crew assignments.
            guard let subject = try? await Store.shared.object(id: edge.subjectId), subject.isTeam else {
                continue
            }
            let teamName = try? await fetchObjectName(id: edge.subjectId)
            let projectName = try? await fetchObjectName(id: projectId)
            assignments.append(ProjectTeamAssignment(
                id: edge.id, projectId: projectId, teamId: edge.subjectId,
                assignedAt: edge.validFrom,
                assignedBy: edge.createdBy ?? edge.subjectId,
                teamName: teamName, projectName: projectName
            ))
        }
        return assignments
    }

    func fetchProjectsForTeam(teamId: UUID) async throws -> [ProjectTeamAssignment] {
        let rels = try await Store.shared.edges(
            subjectId: teamId,
            predicate: .assignedToProject,
            activeOnly: true
        ).sorted { $0.validFrom > $1.validFrom }

        var assignments: [ProjectTeamAssignment] = []
        for edge in rels {
            let teamName = try? await fetchObjectName(id: teamId)
            let projectName = try? await fetchObjectName(id: edge.targetId)
            assignments.append(ProjectTeamAssignment(
                id: edge.id, projectId: edge.targetId, teamId: teamId,
                assignedAt: edge.validFrom,
                assignedBy: edge.createdBy ?? teamId,
                teamName: teamName, projectName: projectName
            ))
        }
        return assignments
    }

    func fetchProjectsForUser(userId: UUID) async throws -> [ProjectTeamAssignment] {
        let memberships = try await fetchTeamMembershipsForUser(userId: userId)
        var seen = Set<UUID>()
        var result: [ProjectTeamAssignment] = []
        for membership in memberships {
            let assignments = try await fetchProjectsForTeam(teamId: membership.teamId)
            for a in assignments where seen.insert(a.projectId).inserted {
                result.append(a)
            }
        }
        return result.sorted { ($0.projectName ?? "") < ($1.projectName ?? "") }
    }

    // MARK: - Private Helpers

    private func fetchMemberCount(teamId: UUID) async throws -> Int {
        let members = try await Store.shared.edges(
            targetId: teamId,
            predicate: .memberOf,
            activeOnly: true
        )
        return members.count
    }

    private func fetchObjectName(id: UUID) async throws -> String {
        if let object = try await Store.shared.object(id: id) {
            return object.name
        }
        throw NSError(domain: "TeamService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Object not found"])
    }

    private func resolveOrgId(companyId: UUID?) async throws -> UUID {
        if let companyId { return companyId }
        return try await OrganizationRepository().ensurePersonalOrgId()
    }

    private func resolveOrgIdForObject(_ objectId: UUID) async throws -> UUID {
        guard let object = try await Store.shared.object(id: objectId) else {
            throw NSError(domain: "TeamService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Object not found"])
        }
        return object.orgId
    }
}
