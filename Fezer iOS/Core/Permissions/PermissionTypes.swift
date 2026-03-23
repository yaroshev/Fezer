import Foundation

// MARK: - Capabilities

/// Atomic permission capabilities. Each one maps to a single action a user can or cannot perform.
enum Permission: String, CaseIterable, Codable, Hashable {

    // Organization
    case orgManageMembers
    case orgManageTeams
    case orgManageProjects
    case orgManageInventory
    case orgManageSettings
    case orgViewAnalytics
    case orgDelete

    // Projects
    case projectEdit
    case projectDelete
    case projectManageTasks
    case projectManageTeam
    case projectManageDrawings
    case projectView

    // Inventory (tools + supplies)
    case inventoryAdd
    case inventoryEdit
    case inventoryDelete
    case inventoryCheckInOut
    case inventoryAssign
    case inventoryView

    // Teams
    case teamEdit
    case teamDelete
    case teamManageMembers
    case teamView

    // People
    case peopleView
    case peopleInvite
    case peopleManage
}

// MARK: - Scopes

/// The context in which a permission is checked.
enum PermissionScope: Hashable {
    case organization(id: UUID)
    case project(id: UUID)
    case team(id: UUID)
    case inventory(companyId: UUID)
    case global
}

// MARK: - Organization Roles

/// Roles assignable at the organization (company) level.
/// Stored in `company_members.role`.
enum OrgRole: String, CaseIterable, Codable, Identifiable {
    case owner
    case admin
    case manager
    case member
    case viewer

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .owner:   return "Owner"
        case .admin:   return "Admin"
        case .manager: return "Manager"
        case .member:  return "Member"
        case .viewer:  return "Viewer"
        }
    }

    var subtitle: String {
        switch self {
        case .owner:   return "Full control"
        case .admin:   return "Everything except delete"
        case .manager: return "Projects, teams & inventory"
        case .member:  return "View & participate"
        case .viewer:  return "Read-only"
        }
    }

    var icon: String {
        switch self {
        case .owner:   return "crown.fill"
        case .admin:   return "shield.checkered"
        case .manager: return "person.badge.key.fill"
        case .member:  return "person.fill"
        case .viewer:  return "eye.fill"
        }
    }

    var rank: Int {
        switch self {
        case .owner:   return 5
        case .admin:   return 4
        case .manager: return 3
        case .member:  return 2
        case .viewer:  return 1
        }
    }

    /// Capabilities granted by this role.
    var permissions: Set<Permission> {
        switch self {
        case .owner:
            return Set(Permission.allCases)

        case .admin:
            return Set(Permission.allCases).subtracting([.orgDelete])

        case .manager:
            return [
                .orgManageTeams, .orgManageProjects, .orgManageInventory,
                .orgViewAnalytics,
                .projectEdit, .projectManageTasks, .projectManageTeam,
                .projectManageDrawings, .projectView,
                .inventoryAdd, .inventoryEdit, .inventoryCheckInOut,
                .inventoryAssign, .inventoryView,
                .teamEdit, .teamManageMembers, .teamView,
                .peopleView, .peopleInvite,
            ]

        case .member:
            return [
                .projectView, .projectManageTasks,
                .inventoryCheckInOut, .inventoryView,
                .teamView,
                .peopleView,
            ]

        case .viewer:
            return [
                .projectView,
                .inventoryView,
                .teamView,
                .peopleView,
            ]
        }
    }

    /// Roles this role is allowed to assign (cannot elevate above own level).
    var assignableRoles: [OrgRole] {
        OrgRole.allCases.filter { $0.rank < self.rank }
    }
}

// MARK: - Project Roles

/// Roles assignable at the project level (future: `project_members` table).
enum ProjectRole: String, CaseIterable, Codable, Identifiable {
    case manager
    case contributor
    case viewer

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .manager:     return "Manager"
        case .contributor: return "Contributor"
        case .viewer:      return "Viewer"
        }
    }

    var subtitle: String {
        switch self {
        case .manager:     return "Full project control"
        case .contributor: return "Tasks & drawings"
        case .viewer:      return "View only"
        }
    }

    var icon: String {
        switch self {
        case .manager:     return "person.badge.key.fill"
        case .contributor: return "hammer.fill"
        case .viewer:      return "eye.fill"
        }
    }

    var permissions: Set<Permission> {
        switch self {
        case .manager:
            return [
                .projectEdit, .projectDelete, .projectManageTasks,
                .projectManageTeam, .projectManageDrawings, .projectView,
            ]
        case .contributor:
            return [.projectManageTasks, .projectManageDrawings, .projectView]
        case .viewer:
            return [.projectView]
        }
    }
}

// MARK: - Inventory Roles

/// Roles for inventory-specific access.
enum InventoryRole: String, CaseIterable, Codable, Identifiable {
    case manager
    case handler
    case viewer

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .manager: return "Warehouse Manager"
        case .handler: return "Handler"
        case .viewer:  return "Viewer"
        }
    }

    var subtitle: String {
        switch self {
        case .manager: return "Full inventory control"
        case .handler: return "Check in/out & report"
        case .viewer:  return "View only"
        }
    }

    var icon: String {
        switch self {
        case .manager: return "shippingbox.fill"
        case .handler: return "hand.raised.fill"
        case .viewer:  return "eye.fill"
        }
    }

    var permissions: Set<Permission> {
        switch self {
        case .manager:
            return [
                .inventoryAdd, .inventoryEdit, .inventoryDelete,
                .inventoryCheckInOut, .inventoryAssign, .inventoryView,
            ]
        case .handler:
            return [.inventoryCheckInOut, .inventoryView]
        case .viewer:
            return [.inventoryView]
        }
    }
}

// MARK: - Resolved Permission Snapshot

/// Immutable snapshot of a user's permissions, produced by the engine.
/// Views observe the engine and read snapshots for UI gating.
struct PermissionSnapshot {
    let orgRoles: [UUID: OrgRole]
    let teamRoles: [UUID: TeamRole]
    let isDeveloper: Bool

    func can(_ permission: Permission) -> Bool {
        if isDeveloper { return true }
        for role in orgRoles.values where role.permissions.contains(permission) {
            return true
        }
        for role in teamRoles.values {
            let teamPerms = Self.teamRolePermissions(role)
            if teamPerms.contains(permission) { return true }
        }
        return false
    }

    func can(_ permission: Permission, in scope: PermissionScope) -> Bool {
        if isDeveloper { return true }

        switch scope {
        case .organization(let id):
            return orgRoles[id]?.permissions.contains(permission) ?? false

        case .project:
            // Fall back to any org-level grant
            return can(permission)

        case .team(let id):
            if let role = teamRoles[id] {
                return Self.teamRolePermissions(role).contains(permission)
            }
            return can(permission)

        case .inventory(let companyId):
            return orgRoles[companyId]?.permissions.contains(permission) ?? false

        case .global:
            return can(permission)
        }
    }

    func highestOrgRole() -> OrgRole? {
        orgRoles.values.max(by: { $0.rank < $1.rank })
    }

    func role(for companyId: UUID) -> OrgRole? {
        orgRoles[companyId]
    }

    private static func teamRolePermissions(_ role: TeamRole) -> Set<Permission> {
        switch role {
        case .leader:
            return [.teamEdit, .teamManageMembers, .teamView]
        case .member:
            return [.teamView]
        }
    }
}
