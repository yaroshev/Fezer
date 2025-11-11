import Foundation
import Supabase

class TeamSupabaseService: ObservableObject {
    static let shared = TeamSupabaseService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let iso8601Formatter = ISO8601DateFormatter()
    private let teamSchema = "api"
    
    private init() {}
    
    // MARK: - Team Management
    
    /// Fetch all teams with member count
    func fetchTeams() async throws -> [Team] {
        print("🔍 TeamService: Fetching all teams")
        
        let response: [TeamWithCreatorResponse] = try await supabase.database
            .schema(teamSchema)
            .from("teams")
            .select("""
                id,
                name,
                description,
                created_by,
                created_at,
                updated_at,
                company_id,
                company:companies!teams_company_id_fkey(name),
                creator:users!teams_created_by_fkey(first_name, last_name)
            """)
            .order("created_at", ascending: false)
            .execute()
            .value
        
        let teams = response.compactMap { teamResponse -> Team? in
            guard let id = UUID(uuidString: teamResponse.id),
                  let createdBy = UUID(uuidString: teamResponse.created_by),
                  let createdAt = iso8601Formatter.date(from: teamResponse.created_at),
                  let updatedAt = iso8601Formatter.date(from: teamResponse.updated_at) else {
                return nil
            }
            
            // Build creator name from user object
            var createdByName: String?
            if let creator = teamResponse.creator {
                if let first = creator.first_name, let last = creator.last_name {
                    createdByName = "\(first) \(last)"
                } else if let first = creator.first_name {
                    createdByName = first
                } else if let last = creator.last_name {
                    createdByName = last
                }
            }
            
            return Team(
                id: id,
                name: teamResponse.name,
                description: teamResponse.description,
                createdAt: createdAt,
                createdBy: createdBy,
                updatedAt: updatedAt,
                companyId: teamResponse.company_id.flatMap { UUID(uuidString: $0) },
                companyName: teamResponse.company?.name,
                createdByName: createdByName,
                memberCount: teamResponse.member_count ?? 0
            )
        }
        
        print("✅ TeamService: Successfully fetched \(teams.count) teams")
        return teams
    }
    
    /// Search teams by name or description
    func searchTeams(query: String) async throws -> [Team] {
        print("🔍 TeamService: Searching teams with query: '\(query)'")
        
        let response: [TeamWithCreatorResponse] = try await supabase.database
            .schema(teamSchema)
            .from("teams")
            .select("""
                id,
                name,
                description,
                created_by,
                created_at,
                updated_at,
                company_id,
                company:companies!teams_company_id_fkey(name),
                creator:users!teams_created_by_fkey(first_name, last_name)
            """)
            .or("name.ilike.%\(query)%,description.ilike.%\(query)%")
            .order("created_at", ascending: false)
            .execute()
            .value
        
        let teams = response.compactMap { teamResponse -> Team? in
            guard let id = UUID(uuidString: teamResponse.id),
                  let createdBy = UUID(uuidString: teamResponse.created_by),
                  let createdAt = iso8601Formatter.date(from: teamResponse.created_at),
                  let updatedAt = iso8601Formatter.date(from: teamResponse.updated_at) else {
                return nil
            }
            
            // Build creator name from user object
            var createdByName: String?
            if let creator = teamResponse.creator {
                if let first = creator.first_name, let last = creator.last_name {
                    createdByName = "\(first) \(last)"
                } else if let first = creator.first_name {
                    createdByName = first
                } else if let last = creator.last_name {
                    createdByName = last
                }
            }
            
            return Team(
                id: id,
                name: teamResponse.name,
                description: teamResponse.description,
                createdAt: createdAt,
                createdBy: createdBy,
                updatedAt: updatedAt,
                companyId: teamResponse.company_id.flatMap { UUID(uuidString: $0) },
                companyName: teamResponse.company?.name,
                createdByName: createdByName,
                memberCount: teamResponse.member_count ?? 0
            )
        }
        
        print("✅ TeamService: Found \(teams.count) teams for query: '\(query)'")
        return teams
    }
    
    /// Create a new team
    func createTeam(_ team: Team) async throws {
        print("🔍 TeamService: Creating team: \(team.name)")
        
        let teamInsert = TeamInsert(
            id: team.id.uuidString,
            name: team.name,
            description: team.description,
            created_by: team.createdBy.uuidString,
            created_at: iso8601Formatter.string(from: team.createdAt),
            updated_at: iso8601Formatter.string(from: team.updatedAt),
            company_id: team.companyId?.uuidString
        )
        
        // Execute insert; no need to decode response – success is lack of error
        try await supabase.database
            .schema(teamSchema)
            .from("teams")
            .insert(teamInsert)
            .execute()
        
        print("✅ TeamService: Successfully created team: \(team.name)")
    }
    
    /// Update an existing team
    func updateTeam(_ team: Team) async throws {
        print("🔍 TeamService: Updating team: \(team.name)")
        
        let teamUpdate = TeamUpdate(
            name: team.name,
            description: team.description,
            updated_at: iso8601Formatter.string(from: Date()),
            company_id: team.companyId?.uuidString
        )
        
        // Execute update; success indicated by lack of error
        try await supabase.database
            .schema(teamSchema)
            .from("teams")
            .update(teamUpdate)
            .eq("id", value: team.id.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully updated team: \(team.name)")
    }
    
    /// Delete a team (hard delete)
    func deleteTeam(id: UUID) async throws {
        print("🔍 TeamService: Deleting team: \(id)")
        
        // First remove all team members
        try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .delete()
            .eq("team_id", value: id.uuidString)
            .execute()
        
        // Then remove all project assignments
        try await supabase.database
            .schema(teamSchema)
            .from("project_teams")
            .delete()
            .eq("team_id", value: id.uuidString)
            .execute()
        
        // Finally delete the team
        try await supabase.database
            .schema(teamSchema)
            .from("teams")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully deleted team: \(id)")
    }

    // MARK: - Team Member Management
    
    /// Fetch team members for a specific team
    func fetchTeamMembers(for teamId: UUID) async throws -> [TeamMember] {
        print("🔍 TeamService: Fetching members for team: \(teamId)")
        
        let response: [TeamMemberWithUserResponse] = try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .select("""
                id,
                team_id,
                user_id,
                role,
                joined_at,
                user:users!team_members_user_id_fkey(first_name, last_name, email, role)
            """)
            .eq("team_id", value: teamId.uuidString)
            .order("joined_at", ascending: true)
            .execute()
            .value
        
        let members = response.compactMap { memberResponse -> TeamMember? in
            guard let id = UUID(uuidString: memberResponse.id),
                  let teamId = UUID(uuidString: memberResponse.team_id),
                  let userId = UUID(uuidString: memberResponse.user_id),
                  let role = TeamRole(rawValue: memberResponse.role),
                  let joinedAt = iso8601Formatter.date(from: memberResponse.joined_at) else {
                print("❌ TeamService: Invalid team member data for ID: \(memberResponse.id)")
                return nil
            }
            
            let userRole = memberResponse.user?.role.flatMap { User.UserRole(rawValue: $0) }
            
            return TeamMember(
                id: id,
                teamId: teamId,
                userId: userId,
                role: role,
                joinedAt: joinedAt,
                firstName: memberResponse.user?.first_name,
                lastName: memberResponse.user?.last_name,
                email: memberResponse.user?.email,
                userRole: userRole
            )
        }
        
        print("✅ TeamService: Successfully fetched \(members.count) members for team")
        return members
    }
    
    /// Add a member to a team
    func addTeamMember(_ member: TeamMember) async throws {
        print("🔍 TeamService: Adding member to team: \(member.teamId)")
        
        let memberInsert = TeamMemberInsert(
            id: member.id.uuidString,
            team_id: member.teamId.uuidString,
            user_id: member.userId.uuidString,
            role: member.role.rawValue,
            joined_at: iso8601Formatter.string(from: member.joinedAt)
        )
        
        // We don't need to decode the response; the insert either succeeds or throws.
        try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .insert(memberInsert)
            .execute()
        
        print("✅ TeamService: Successfully added member to team")
    }
    
    /// Update team member role
    func updateTeamMemberRole(memberId: UUID, newRole: TeamRole) async throws {
        print("🔍 TeamService: Updating member role: \(memberId) to \(newRole.rawValue)")
        
        let roleUpdate = TeamMemberRoleUpdate(role: newRole.rawValue)
        
        _ = try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .update(roleUpdate)
            .eq("id", value: memberId.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully updated member role")
    }
    
    /// Remove a member from a team
    func removeTeamMember(memberId: UUID) async throws {
        print("🔍 TeamService: Removing member: \(memberId)")
        
        _ = try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .delete()
            .eq("id", value: memberId.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully removed member from team")
    }
    
    /// Fetch team memberships for a specific user
    func fetchTeamMembershipsForUser(userId: UUID) async throws -> [TeamMember] {
        print("🔍 TeamService: Fetching team memberships for user: \(userId)")
        
        let response: [TeamMemberResponse] = try await supabase.database
            .schema(teamSchema)
            .from("team_members")
            .select("id, team_id, user_id, role, joined_at")
            .eq("user_id", value: userId.uuidString)
            .order("joined_at", ascending: true)
            .execute()
            .value
        
        let members = response.compactMap { memberResponse -> TeamMember? in
            guard let id = UUID(uuidString: memberResponse.id),
                  let teamId = UUID(uuidString: memberResponse.team_id),
                  let userId = UUID(uuidString: memberResponse.user_id),
                  let role = TeamRole(rawValue: memberResponse.role),
                  let joinedAt = iso8601Formatter.date(from: memberResponse.joined_at) else {
                return nil
            }
            return TeamMember(
                id: id,
                teamId: teamId,
                userId: userId,
                role: role,
                joinedAt: joinedAt
            )
        }
        
        print("✅ TeamService: Found \(members.count) team memberships for user")
        return members
    }
    
    // MARK: - Project Team Management
    
    /// Assign a team to a project
    func assignTeamToProject(_ assignment: ProjectTeamAssignment) async throws {
        print("🔍 TeamService: Assigning team \(assignment.teamId) to project \(assignment.projectId)")
        
        let assignmentInsert = ProjectTeamInsert(
            id: assignment.id.uuidString,
            project_id: assignment.projectId.uuidString,
            team_id: assignment.teamId.uuidString,
            assigned_at: iso8601Formatter.string(from: assignment.assignedAt),
            assigned_by: assignment.assignedBy.uuidString
        )

        // No decoding necessary – success is indicated by lack of error.
        try await supabase.database
            .schema(teamSchema)
            .from("project_teams")
            .insert(assignmentInsert)
            .execute()
        
        print("✅ TeamService: Successfully assigned team to project")
    }
    
    /// Remove team assignment from project
    func removeTeamFromProject(assignmentId: UUID) async throws {
        print("🔍 TeamService: Removing team assignment: \(assignmentId)")
        
        let _: [ProjectTeamResponse] = try await supabase.database
            .schema(teamSchema)
            .from("project_teams")
            .delete()
            .eq("id", value: assignmentId.uuidString)
            .execute()
            .value
        
        print("✅ TeamService: Successfully removed team assignment")
    }
    
    /// Fetch teams assigned to a project
    func fetchTeamsForProject(projectId: UUID) async throws -> [ProjectTeamAssignment] {
        print("🔍 TeamService: Fetching teams for project: \(projectId)")
        
        let response: [ProjectTeamWithDetailsResponse] = try await supabase.database
            .schema(teamSchema)
            .from("project_teams")
            .select("""
                id,
                project_id,
                team_id,
                assigned_at,
                assigned_by,
                team:teams!project_teams_team_id_fkey(name),
                project:projects!project_teams_project_id_fkey(name),
                assigner:users!project_teams_assigned_by_fkey(first_name, last_name)
            """)
            .eq("project_id", value: projectId.uuidString)
            .order("assigned_at", ascending: false)
            .execute()
            .value
        
        let assignments = response.compactMap { assignmentResponse -> ProjectTeamAssignment? in
            guard let id = UUID(uuidString: assignmentResponse.id),
                  let projectId = UUID(uuidString: assignmentResponse.project_id),
                  let teamId = UUID(uuidString: assignmentResponse.team_id),
                  let assignedBy = UUID(uuidString: assignmentResponse.assigned_by),
                  let assignedAt = iso8601Formatter.date(from: assignmentResponse.assigned_at) else {
                return nil
            }
            
            var assignedByName: String?
            if let assigner = assignmentResponse.assigner {
                if let first = assigner.first_name, let last = assigner.last_name {
                    assignedByName = "\(first) \(last)"
                } else if let first = assigner.first_name {
                    assignedByName = first
                } else if let last = assigner.last_name {
                    assignedByName = last
                }
            }
            
            return ProjectTeamAssignment(
                id: id,
                projectId: projectId,
                teamId: teamId,
                assignedAt: assignedAt,
                assignedBy: assignedBy,
                teamName: assignmentResponse.team?.name,
                projectName: assignmentResponse.project?.name,
                assignedByName: assignedByName
            )
        }
        
        print("✅ TeamService: Successfully fetched \(assignments.count) team assignments")
        return assignments
    }

    /// Fetch projects assigned to this team
    func fetchProjectsForTeam(teamId: UUID) async throws -> [ProjectTeamAssignment] {
        print("🔍 TeamService: Fetching projects for team: \(teamId)")

        let response: [ProjectTeamWithDetailsResponse] = try await supabase.database
            .schema(teamSchema)
            .from("project_teams")
            .select("""
                id,
                project_id,
                team_id,
                assigned_at,
                assigned_by,
                team:teams!project_teams_team_id_fkey(name),
                project:projects!project_teams_project_id_fkey(name),
                assigner:users!project_teams_assigned_by_fkey(first_name, last_name)
            """)
            .eq("team_id", value: teamId.uuidString)
            .order("assigned_at", ascending: false)
            .execute()
            .value

        let assignments = response.compactMap { assignmentResponse -> ProjectTeamAssignment? in
            guard let id = UUID(uuidString: assignmentResponse.id),
                  let projectId = UUID(uuidString: assignmentResponse.project_id),
                  let teamId = UUID(uuidString: assignmentResponse.team_id),
                  let assignedBy = UUID(uuidString: assignmentResponse.assigned_by),
                  let assignedAt = iso8601Formatter.date(from: assignmentResponse.assigned_at) else {
                return nil
            }

            var assignedByName: String?
            if let assigner = assignmentResponse.assigner {
                if let first = assigner.first_name, let last = assigner.last_name {
                    assignedByName = "\(first) \(last)"
                } else if let first = assigner.first_name {
                    assignedByName = first
                } else if let last = assigner.last_name {
                    assignedByName = last
                }
            }

            return ProjectTeamAssignment(
                id: id,
                projectId: projectId,
                teamId: teamId,
                assignedAt: assignedAt,
                assignedBy: assignedBy,
                teamName: assignmentResponse.team?.name,
                projectName: assignmentResponse.project?.name,
                assignedByName: assignedByName
            )
        }

        print("✅ TeamService: Successfully fetched \(assignments.count) projects for team")
        return assignments
    }
    
    // MARK: - Squad Management
    
    /// Fetch squads for a specific team
    func fetchSquads(for teamId: UUID) async throws -> [Squad] {
        print("🔍 TeamService: Fetching squads for team: \(teamId)")
        
        let response: [SquadWithDetailsResponse] = try await supabase.database
            .schema(teamSchema)
            .from("squads")
            .select("""
                id,
                team_id,
                name,
                lead_id,
                created_at,
                created_by,
                updated_at,
                lead:users!squads_lead_id_fkey(first_name, last_name)
            """)
            .eq("team_id", value: teamId.uuidString)
            .order("created_at", ascending: true)
            .execute()
            .value
        
        let squads = response.compactMap { squadResponse -> Squad? in
            guard let id = UUID(uuidString: squadResponse.id),
                  let teamId = UUID(uuidString: squadResponse.team_id),
                  let createdBy = UUID(uuidString: squadResponse.created_by),
                  let createdAt = iso8601Formatter.date(from: squadResponse.created_at),
                  let updatedAt = iso8601Formatter.date(from: squadResponse.updated_at) else {
                return nil
            }
            
            let leadId = squadResponse.lead_id.flatMap { UUID(uuidString: $0) }
            
            var leadName: String?
            if let lead = squadResponse.lead {
                if let first = lead.first_name, let last = lead.last_name {
                    leadName = "\(first) \(last)"
                } else if let first = lead.first_name {
                    leadName = first
                } else if let last = lead.last_name {
                    leadName = last
                }
            }
            
            return Squad(
                id: id,
                teamId: teamId,
                name: squadResponse.name,
                leadId: leadId,
                createdAt: createdAt,
                createdBy: createdBy,
                updatedAt: updatedAt,
                leadName: leadName,
                memberCount: squadResponse.member_count ?? 0
            )
        }
        
        print("✅ TeamService: Successfully fetched \(squads.count) squads for team")
        return squads
    }
    
    /// Create a new squad
    func createSquad(_ squad: Squad) async throws {
        print("🔍 TeamService: Creating squad: \(squad.name)")
        
        let squadInsert = SquadInsert(
            id: squad.id.uuidString,
            team_id: squad.teamId.uuidString,
            name: squad.name,
            lead_id: squad.leadId?.uuidString,
            created_at: iso8601Formatter.string(from: squad.createdAt),
            created_by: squad.createdBy.uuidString,
            updated_at: iso8601Formatter.string(from: squad.updatedAt)
        )
        
        try await supabase.database
            .schema(teamSchema)
            .from("squads")
            .insert(squadInsert)
            .execute()
        
        print("✅ TeamService: Successfully created squad: \(squad.name)")
    }
    
    /// Update an existing squad
    func updateSquad(_ squad: Squad) async throws {
        print("🔍 TeamService: Updating squad: \(squad.name)")
        
        let squadUpdate = SquadUpdate(
            name: squad.name,
            lead_id: squad.leadId?.uuidString,
            updated_at: iso8601Formatter.string(from: Date())
        )
        
        try await supabase.database
            .schema(teamSchema)
            .from("squads")
            .update(squadUpdate)
            .eq("id", value: squad.id.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully updated squad: \(squad.name)")
    }
    
    /// Delete a squad
    func deleteSquad(id: UUID) async throws {
        print("🔍 TeamService: Deleting squad: \(id)")
        
        // First remove all squad members
        try await supabase.database
            .schema(teamSchema)
            .from("squad_members")
            .delete()
            .eq("squad_id", value: id.uuidString)
            .execute()
        
        // Then delete the squad
        try await supabase.database
            .schema(teamSchema)
            .from("squads")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully deleted squad: \(id)")
    }
    
    // MARK: - Squad Member Management
    
    /// Fetch squad members for a specific squad
    func fetchSquadMembers(for squadId: UUID) async throws -> [SquadMember] {
        print("🔍 TeamService: Fetching members for squad: \(squadId)")
        
        let response: [SquadMemberWithUserResponse] = try await supabase.database
            .schema(teamSchema)
            .from("squad_members")
            .select("""
                id,
                squad_id,
                user_id,
                role,
                joined_at,
                user:users!squad_members_user_id_fkey(first_name, last_name, email, role)
            """)
            .eq("squad_id", value: squadId.uuidString)
            .order("joined_at", ascending: true)
            .execute()
            .value
        
        let members = response.compactMap { memberResponse -> SquadMember? in
            guard let id = UUID(uuidString: memberResponse.id),
                  let squadId = UUID(uuidString: memberResponse.squad_id),
                  let userId = UUID(uuidString: memberResponse.user_id),
                  let role = SquadRole(rawValue: memberResponse.role),
                  let joinedAt = iso8601Formatter.date(from: memberResponse.joined_at) else {
                return nil
            }
            
            let userRole = memberResponse.user?.role.flatMap { User.UserRole(rawValue: $0) }
            
            return SquadMember(
                id: id,
                squadId: squadId,
                userId: userId,
                role: role,
                joinedAt: joinedAt,
                firstName: memberResponse.user?.first_name,
                lastName: memberResponse.user?.last_name,
                email: memberResponse.user?.email,
                userRole: userRole
            )
        }
        
        print("✅ TeamService: Successfully fetched \(members.count) members for squad")
        return members
    }
    
    /// Add a member to a squad
    func addSquadMember(_ member: SquadMember) async throws {
        print("🔍 TeamService: Adding member to squad: \(member.squadId)")
        
        let memberInsert = SquadMemberInsert(
            id: member.id.uuidString,
            squad_id: member.squadId.uuidString,
            user_id: member.userId.uuidString,
            role: member.role.rawValue,
            joined_at: iso8601Formatter.string(from: member.joinedAt)
        )
        
        try await supabase.database
            .schema(teamSchema)
            .from("squad_members")
            .insert(memberInsert)
            .execute()
        
        print("✅ TeamService: Successfully added member to squad")
    }
    
    /// Update squad member role
    func updateSquadMemberRole(memberId: UUID, newRole: SquadRole) async throws {
        print("🔍 TeamService: Updating squad member role: \(memberId) to \(newRole.rawValue)")
        
        let roleUpdate = SquadMemberRoleUpdate(role: newRole.rawValue)
        
        try await supabase.database
            .schema(teamSchema)
            .from("squad_members")
            .update(roleUpdate)
            .eq("id", value: memberId.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully updated squad member role")
    }
    
    /// Remove a member from a squad
    func removeSquadMember(memberId: UUID) async throws {
        print("🔍 TeamService: Removing squad member: \(memberId)")
        
        try await supabase.database
            .schema(teamSchema)
            .from("squad_members")
            .delete()
            .eq("id", value: memberId.uuidString)
            .execute()
        
        print("✅ TeamService: Successfully removed member from squad")
    }
} 