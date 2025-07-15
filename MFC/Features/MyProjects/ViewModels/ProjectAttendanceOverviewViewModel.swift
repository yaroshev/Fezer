import Foundation
import SwiftUI

@MainActor
final class ProjectAttendanceOverviewViewModel: ObservableObject {
    // Dependencies
    private let teamManager = TeamManager.shared
    private let clockInManager = ClockInOutManager.shared
    
    // Input
    let projectId: UUID
    
    // Published State
    @Published var isLoading = false
    @Published var assignedMembers: [ProjectMember] = []
    @Published var presentMembers: [ProjectMember] = []
    @Published var expectedAttendance: Int = 0
    @Published var actualAttendance: Int = 0
    
    // Computed properties
    var totalAssignedCount: Int { assignedMembers.count }
    var presentCount: Int { presentMembers.count }
    var attendancePercentage: Double {
        guard totalAssignedCount > 0 else { return 0.0 }
        return Double(presentCount) / Double(totalAssignedCount) * 100
    }
    
    init(projectId: UUID) {
        self.projectId = projectId
    }
    
    func loadAttendanceData() async {
        isLoading = true
        
        // Load project teams first
        await teamManager.loadProjectTeams(for: projectId)
        let projectTeams = teamManager.getProjectTeams(for: projectId)
        
        // Get all team members from assigned teams
        var allMembers: [ProjectMember] = []
        for assignment in projectTeams {
            await teamManager.loadTeamMembers(for: assignment.teamId)
            let teamMembers = teamManager.getTeamMembers(for: assignment.teamId)
            
            for member in teamMembers {
                let projectMember = ProjectMember(
                    userId: member.userId,
                    firstName: member.firstName,
                    lastName: member.lastName,
                    email: member.email,
                    teamId: assignment.teamId,
                    teamName: assignment.teamName,
                    role: member.role,
                    isPresent: false // Will be updated below
                )
                allMembers.append(projectMember)
            }
        }
        
        // Remove duplicates (user might be in multiple teams)
        let uniqueMembers = Array(Set(allMembers))
        assignedMembers = uniqueMembers
        
        // Check who is clocked in (present)
        // This is a simplified check - in real implementation you'd check clock-in status
        presentMembers = assignedMembers.filter { member in
            // For now, simulate some present members
            // In real implementation, check if user is clocked in for this project
            Bool.random()
        }
        
        // Update presence status
        for i in 0..<assignedMembers.count {
            assignedMembers[i].isPresent = presentMembers.contains { $0.userId == assignedMembers[i].userId }
        }
        
        expectedAttendance = assignedMembers.count
        actualAttendance = presentMembers.count
        
        isLoading = false
    }
    
    func refreshAttendanceData() async {
        await loadAttendanceData()
    }
}

// MARK: - Project Member Model
struct ProjectMember: Identifiable, Hashable {
    let id = UUID()
    let userId: UUID
    let firstName: String?
    let lastName: String?
    let email: String?
    let teamId: UUID
    let teamName: String?
    let role: TeamRole
    var isPresent: Bool
    
    var displayName: String {
        if let first = firstName, let last = lastName {
            return "\(first) \(last)"
        } else if let first = firstName {
            return first
        } else if let email = email {
            return email
        } else {
            return "Unknown User"
        }
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(userId)
    }
    
    static func == (lhs: ProjectMember, rhs: ProjectMember) -> Bool {
        lhs.userId == rhs.userId
    }
} 