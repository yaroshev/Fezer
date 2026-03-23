import Foundation
import Supabase

/// Central permissions engine. Loads the current user's role assignments from
/// Supabase, caches them in memory, and exposes both imperative checks and a
/// reactive `PermissionSnapshot` that SwiftUI views can observe.
///
/// **Usage:**
/// ```swift
/// // Imperative
/// if PermissionEngine.shared.can(.inventoryAdd) { … }
///
/// // Scoped
/// if PermissionEngine.shared.can(.projectEdit, in: .project(id: pid)) { … }
///
/// // Reactive (SwiftUI)
/// @ObservedObject var permissions = PermissionEngine.shared
/// if permissions.snapshot.can(.teamManageMembers, in: .team(id: tid)) { … }
/// ```
@MainActor
final class PermissionEngine: ObservableObject {

    static let shared = PermissionEngine()
    
    /// Feature flag: when `false`, the permissions system is effectively disabled.
    /// All permission checks will return allowed, and no Supabase permission loads/mutations will run.
    private static let isEnabled = true

    // MARK: - Published state

    @Published private(set) var snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: !isEnabled)
    @Published private(set) var isLoaded = !isEnabled

    // MARK: - Private

    private let supabase = SupabaseService.shared.supabaseClient
    private var loadTask: Task<Void, Never>?

    private init() {}

    // MARK: - Convenience pass-throughs

    func can(_ permission: Permission) -> Bool {
        snapshot.can(permission)
    }

    func can(_ permission: Permission, in scope: PermissionScope) -> Bool {
        snapshot.can(permission, in: scope)
    }

    var isDeveloper: Bool {
        snapshot.isDeveloper
    }

    // MARK: - Scoped helpers

    func canManageInventory(for companyId: UUID? = nil) -> Bool {
        if let id = companyId {
            return can(.orgManageInventory, in: .organization(id: id))
        }
        return can(.orgManageInventory)
    }

    func canManageProject(_ projectId: UUID) -> Bool {
        can(.projectEdit, in: .project(id: projectId))
    }

    func canManageTeam(_ teamId: UUID) -> Bool {
        can(.teamManageMembers, in: .team(id: teamId))
    }

    func isOwner(of companyId: UUID) -> Bool {
        snapshot.role(for: companyId) == .owner
    }

    func orgRole(for companyId: UUID) -> OrgRole? {
        snapshot.role(for: companyId)
    }

    // MARK: - Loading

    /// Load (or reload) the current user's permission data.
    /// Safe to call multiple times; concurrent calls are coalesced.
    func load() {
        guard Self.isEnabled else {
            // Permissions are disabled: treat as fully allowed and "loaded".
            snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: true)
            isLoaded = true
            return
        }
        loadTask?.cancel()
        loadTask = Task { await _load() }
    }

    /// Reset all cached permissions (e.g. on sign-out).
    func reset() {
        guard Self.isEnabled else {
            snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: true)
            isLoaded = true
            return
        }
        loadTask?.cancel()
        snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: false)
        isLoaded = false
    }

    private func _load() async {
        guard Self.isEnabled else { return }
        guard let user = AuthManager.shared.currentUser else {
            reset()
            return
        }

        let userId = user.id.uuidString
        let dev = user.role == .developer

        var orgRoles: [UUID: OrgRole] = [:]
        var teamRoles: [UUID: TeamRole] = [:]

        do {
            let members: [CompanyMemberRoleRow] = try await supabase
                .schema("api")
                .from("company_members")
                .select("company_id, role")
                .eq("user_id", value: userId)
                .execute()
                .value

            for m in members {
                guard let cid = UUID(uuidString: m.company_id) else { continue }
                orgRoles[cid] = OrgRole(rawValue: m.role ?? "member") ?? .member
            }
        } catch {
            print("[PermissionEngine] org roles load failed: \(error)")
        }

        do {
            let members: [TeamMemberRoleRow] = try await supabase
                .schema("api")
                .from("team_members")
                .select("team_id, role")
                .eq("user_id", value: userId)
                .execute()
                .value

            for m in members {
                guard let tid = UUID(uuidString: m.team_id) else { continue }
                teamRoles[tid] = TeamRole(rawValue: m.role) ?? .member
            }
        } catch {
            print("[PermissionEngine] team roles load failed: \(error)")
        }

        guard !Task.isCancelled else { return }

        snapshot = PermissionSnapshot(orgRoles: orgRoles, teamRoles: teamRoles, isDeveloper: dev)
        isLoaded = true
    }

    // MARK: - Role mutations

    /// Change a user's org-level role within a company.
    func setOrgRole(_ role: OrgRole, for userId: UUID, in companyId: UUID) async throws {
        guard Self.isEnabled else { return }
        try await supabase
            .schema("api")
            .from("company_members")
            .update(["role": role.rawValue])
            .eq("user_id", value: userId.uuidString)
            .eq("company_id", value: companyId.uuidString)
            .execute()

        load()
    }

    /// Change a user's team-level role.
    func setTeamRole(_ role: TeamRole, for userId: UUID, in teamId: UUID) async throws {
        guard Self.isEnabled else { return }
        try await supabase
            .schema("api")
            .from("team_members")
            .update(["role": role.rawValue])
            .eq("user_id", value: userId.uuidString)
            .eq("team_id", value: teamId.uuidString)
            .execute()

        load()
    }
}

// MARK: - Lightweight Codable rows for permission queries

private struct CompanyMemberRoleRow: Codable {
    let company_id: String
    let role: String?
}

private struct TeamMemberRoleRow: Codable {
    let team_id: String
    let role: String
}
