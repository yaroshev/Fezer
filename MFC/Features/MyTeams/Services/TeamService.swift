import Foundation
import Supabase

class TeamSupabaseService: ObservableObject {
    static let shared = TeamSupabaseService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let iso8601Formatter = ISO8601DateFormatter()
    
    private init() {}
    
    // MARK: - Team Management
    
    /// Fetch all teams with member count
    func fetchTeams() async throws -> [Team] {
        print("🔍 TeamService: Fetching all teams")
        
        let response: [TeamWithCreatorResponse] = try await supabase.database
            .from("teams")
            .select("""
                id,
                name,
                description,
                created_by,
                created_at,
                updated_at,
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
                createdByName: createdByName,
                memberCount: 0 // We'll get this separately or in a different query
            )
        }
        
        print("✅ TeamService: Successfully fetched \(teams.count) teams")
        return teams
    }
    
    /// Search teams by name or description
    func searchTeams(query: String) async throws -> [Team] {
        print("🔍 TeamService: Searching teams with query: '\(query)'")
        
        let response: [TeamWithCreatorResponse] = try await supabase.database
            .from("teams")
            .select("""
                id,
                name,
                description,
                created_by,
                created_at,
                updated_at,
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
                createdByName: createdByName,
                memberCount: 0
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
            updated_at: iso8601Formatter.string(from: team.updatedAt)
        )
        
        let _: [TeamResponse] = try await supabase.database
            .from("teams")
            .insert(teamInsert)
            .execute()
            .value
        
        print("✅ TeamService: Successfully created team: \(team.name)")
    }
    
    /// Update an existing team
    func updateTeam(_ team: Team) async throws {
        print("🔍 TeamService: Updating team: \(team.name)")
        
        let teamUpdate = TeamUpdate(
            name: team.name,
            description: team.description,
            updated_at: iso8601Formatter.string(from: Date())
        )
        
        let _: [TeamResponse] = try await supabase.database
            .from("teams")
            .update(teamUpdate)
            .eq("id", value: team.id.uuidString)
            .execute()
            .value
        
        print("✅ TeamService: Successfully updated team: \(team.name)")
    }
    
    /// Delete a team (hard delete)
    func deleteTeam(id: UUID) async throws {
        print("🔍 TeamService: Deleting team: \(id)")
        
        // First remove all team members
        let _: [TeamMemberResponse] = try await supabase.database
            .from("team_members")
            .delete()
            .eq("team_id", value: id.uuidString)
            .execute()
            .value
        
        // Then remove all project assignments
        let _: [ProjectTeamResponse] = try await supabase.database
            .from("project_teams")
            .delete()
            .eq("team_id", value: id.uuidString)
            .execute()
            .value
        
        // Finally delete the team
        let _: [TeamResponse] = try await supabase.database
            .from("teams")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
            .value
        
        print("✅ TeamService: Successfully deleted team: \(id)")
    }

    // MARK: - Team Member Management
    
    /// Fetch team members for a specific team
    func fetchTeamMembers(for teamId: UUID) async throws -> [TeamMember] {
        print("🔍 TeamService: Fetching members for team: \(teamId)")
        
        let response: [TeamMemberWithUserResponse] = try await supabase.database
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
        
        let _: [TeamMemberResponse] = try await supabase.database
            .from("team_members")
            .insert(memberInsert)
            .execute()
            .value
        
        print("✅ TeamService: Successfully added member to team")
    }
    
    /// Update team member role
    func updateTeamMemberRole(memberId: UUID, newRole: TeamRole) async throws {
        print("🔍 TeamService: Updating member role: \(memberId) to \(newRole.rawValue)")
        
        let roleUpdate = TeamMemberRoleUpdate(role: newRole.rawValue)
        
        let _: [TeamMemberResponse] = try await supabase.database
            .from("team_members")
            .update(roleUpdate)
            .eq("id", value: memberId.uuidString)
            .execute()
            .value
        
        print("✅ TeamService: Successfully updated member role")
    }
    
    /// Remove a member from a team
    func removeTeamMember(memberId: UUID) async throws {
        print("🔍 TeamService: Removing member: \(memberId)")
        
        let _: [TeamMemberResponse] = try await supabase.database
            .from("team_members")
            .delete()
            .eq("id", value: memberId.uuidString)
            .execute()
            .value
        
        print("✅ TeamService: Successfully removed member from team")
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
        
        let _: [ProjectTeamResponse] = try await supabase.database
            .from("project_teams")
            .insert(assignmentInsert)
            .execute()
            .value
        
        print("✅ TeamService: Successfully assigned team to project")
    }
    
    /// Remove team assignment from project
    func removeTeamFromProject(assignmentId: UUID) async throws {
        print("🔍 TeamService: Removing team assignment: \(assignmentId)")
        
        let _: [ProjectTeamResponse] = try await supabase.database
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
} 