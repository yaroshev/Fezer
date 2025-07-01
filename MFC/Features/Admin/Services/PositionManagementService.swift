import Foundation
import Supabase

// MARK: - Position Management Service
class PositionManagementService: ObservableObject {
    static let shared = PositionManagementService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Position CRUD Operations
    
    /// Fetch all positions
    func fetchAllPositions() async throws -> [Position] {
        print("PositionManagementService: Fetching all positions")
        
        let response = try await supabase
            .from("positions")
            .select("*")
            .eq("is_active", value: true)
            .order("created_at", ascending: false)
            .execute()
        
        guard let positions = try? JSONDecoder().decode([Position].self, from: response.data) else {
            print("PositionManagementService: Failed to decode positions")
            return []
        }
        
        print("PositionManagementService: Successfully fetched \(positions.count) positions")
        return positions
    }
    
    /// Fetch positions with user count
    func fetchPositionsWithUsers() async throws -> [PositionWithUsers] {
        print("PositionManagementService: Fetching positions with user assignments")
        
        let positions = try await fetchAllPositions()
        var positionsWithUsers: [PositionWithUsers] = []
        
        for position in positions {
            let assignedUsers = try await fetchUsersForPosition(positionId: position.id)
            let positionWithUsers = PositionWithUsers(
                position: position,
                assignedUsers: assignedUsers,
                userCount: assignedUsers.count
            )
            positionsWithUsers.append(positionWithUsers)
        }
        
        print("PositionManagementService: Successfully fetched \(positionsWithUsers.count) positions with user data")
        return positionsWithUsers
    }
    
    /// Create a new position
    func createPosition(title: String, description: String?, department: String?, level: Position.PositionLevel, createdBy: UUID) async throws -> Position {
        print("PositionManagementService: Creating new position: \(title)")
        
        let createRequest = PositionCreateRequest(
            title: title,
            description: description,
            department: department,
            level: level.rawValue,
            created_by: createdBy.uuidString
        )
        
        let response = try await supabase
            .from("positions")
            .insert(createRequest)
            .select()
            .single()
            .execute()
        
        guard let position = try? JSONDecoder().decode(Position.self, from: response.data) else {
            print("PositionManagementService: Failed to decode created position")
            throw PositionError.creationFailed
        }
        
        print("PositionManagementService: Successfully created position: \(position.title)")
        return position
    }
    
    /// Update an existing position
    func updatePosition(positionId: UUID, title: String?, description: String?, department: String?, level: Position.PositionLevel?) async throws {
        print("PositionManagementService: Updating position: \(positionId)")
        
        let updateRequest = PositionUpdateRequest(
            title: title,
            description: description,
            department: department,
            level: level?.rawValue,
            updated_at: ISO8601DateFormatter().string(from: Date())
        )
        
        let _ = try await supabase
            .from("positions")
            .update(updateRequest)
            .eq("id", value: positionId.uuidString)
            .execute()
        
        print("PositionManagementService: Successfully updated position")
    }
    
    /// Delete a position (soft delete)
    func deletePosition(positionId: UUID) async throws {
        print("PositionManagementService: Deleting position: \(positionId)")
        
        let deleteRequest = PositionDeleteRequest(
            is_active: false,
            updated_at: ISO8601DateFormatter().string(from: Date())
        )
        
        let _ = try await supabase
            .from("positions")
            .update(deleteRequest)
            .eq("id", value: positionId.uuidString)
            .execute()
        
        print("PositionManagementService: Successfully deleted position")
    }
    
    // MARK: - User-Position Assignment Operations
    
    /// Assign a user to a position
    func assignUserToPosition(userId: UUID, positionId: UUID, assignedBy: UUID, isPrimary: Bool = true) async throws {
        print("PositionManagementService: Assigning user \(userId) to position \(positionId)")
        
        let assignmentRequest = UserPositionAssignmentRequest(
            user_id: userId.uuidString,
            position_id: positionId.uuidString,
            assigned_by: assignedBy.uuidString,
            is_primary: isPrimary
        )
        
        let _ = try await supabase
            .from("user_positions")
            .insert(assignmentRequest)
            .execute()
        
        print("PositionManagementService: Successfully assigned user to position")
    }
    
    /// Remove a user from a position
    func removeUserFromPosition(userId: UUID, positionId: UUID) async throws {
        print("PositionManagementService: Removing user \(userId) from position \(positionId)")
        
        let _ = try await supabase
            .from("user_positions")
            .delete()
            .eq("user_id", value: userId.uuidString)
            .eq("position_id", value: positionId.uuidString)
            .execute()
        
        print("PositionManagementService: Successfully removed user from position")
    }
    
    /// Fetch users assigned to a specific position
    func fetchUsersForPosition(positionId: UUID) async throws -> [User] {
        print("PositionManagementService: Fetching users for position: \(positionId)")
        
        let response = try await supabase
            .from("user_positions")
            .select("""
                user_id,
                users:user_id (
                    id, email, first_name, last_name, role, 
                    phone_number, avatar_url, date_of_birth, 
                    bio, department, position
                )
            """)
            .eq("position_id", value: positionId.uuidString)
            .execute()
        
        // Parse the response to extract users
        guard let data = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
            print("PositionManagementService: Failed to parse user position data")
            return []
        }
        
        var users: [User] = []
        for item in data {
            if let userData = item["users"] as? [String: Any],
               let id = userData["id"] as? String,
               let email = userData["email"] as? String,
               let role = userData["role"] as? String {
                
                let user = User(
                    id: UUID(uuidString: id) ?? UUID(),
                    email: email,
                    firstName: userData["first_name"] as? String,
                    lastName: userData["last_name"] as? String,
                    role: User.UserRole(rawValue: role) ?? .employee,
                    phoneNumber: userData["phone_number"] as? String,
                    avatarUrl: userData["avatar_url"] as? String,
                    dateOfBirth: nil, // Parse if needed
                    bio: userData["bio"] as? String,
                    department: userData["department"] as? String,
                    position: userData["position"] as? String
                )
                users.append(user)
            }
        }
        
        print("PositionManagementService: Found \(users.count) users for position")
        return users
    }
    
    /// Fetch positions assigned to a specific user
    func fetchPositionsForUser(userId: UUID) async throws -> [Position] {
        print("PositionManagementService: Fetching positions for user: \(userId)")
        
        let response = try await supabase
            .from("user_positions")
            .select("""
                position_id,
                positions:position_id (
                    id, title, description, department, level,
                    created_by, created_at, updated_at, is_active
                )
            """)
            .eq("user_id", value: userId.uuidString)
            .execute()
        
        // Parse the response to extract positions
        guard let data = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
            print("PositionManagementService: Failed to parse user position data")
            return []
        }
        
        var positions: [Position] = []
        for item in data {
            if let positionData = item["positions"] as? [String: Any] {
                if let positionJson = try? JSONSerialization.data(withJSONObject: positionData),
                   let position = try? JSONDecoder().decode(Position.self, from: positionJson) {
                    positions.append(position)
                }
            }
        }
        
        print("PositionManagementService: Found \(positions.count) positions for user")
        return positions
    }
    
    /// Get position statistics
    func getPositionStats() async throws -> PositionStats {
        print("PositionManagementService: Fetching position statistics")
        
        async let totalPositions = getTotalPositionCount()
        async let totalAssignments = getTotalAssignmentCount()
        async let departmentStats = getDepartmentStats()
        
        let stats = PositionStats(
            totalPositions: try await totalPositions,
            totalAssignments: try await totalAssignments,
            departmentBreakdown: try await departmentStats
        )
        
        print("PositionManagementService: Stats - Positions: \(stats.totalPositions), Assignments: \(stats.totalAssignments)")
        return stats
    }
    
    // MARK: - Private Helper Methods
    
    private func getTotalPositionCount() async throws -> Int {
        let response = try await supabase
            .from("positions")
            .select("id", head: true, count: .exact)
            .eq("is_active", value: true)
            .execute()
        return response.count ?? 0
    }
    
    private func getTotalAssignmentCount() async throws -> Int {
        let response = try await supabase
            .from("user_positions")
            .select("id", head: true, count: .exact)
            .execute()
        return response.count ?? 0
    }
    
    private func getDepartmentStats() async throws -> [String: Int] {
        let positions = try await fetchAllPositions()
        var departmentCounts: [String: Int] = [:]
        
        for position in positions {
            let department = position.department ?? "Unassigned"
            departmentCounts[department, default: 0] += 1
        }
        
        return departmentCounts
    }
}

// MARK: - Position Stats Model
struct PositionStats {
    let totalPositions: Int
    let totalAssignments: Int
    let departmentBreakdown: [String: Int]
}

// MARK: - Position Errors
enum PositionError: Error {
    case creationFailed
    case updateFailed
    case deletionFailed
    case assignmentFailed
    case notFound
    
    var localizedDescription: String {
        switch self {
        case .creationFailed:
            return "Failed to create position"
        case .updateFailed:
            return "Failed to update position"
        case .deletionFailed:
            return "Failed to delete position"
        case .assignmentFailed:
            return "Failed to assign user to position"
        case .notFound:
            return "Position not found"
        }
    }
} 