import Foundation

@MainActor
final class PermissionEngine: ObservableObject {

    static let shared = PermissionEngine()

    private static let isEnabled = true

    // MARK: - Published state

    @Published private(set) var snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: !isEnabled)
    @Published private(set) var isLoaded = !isEnabled

    // MARK: - Private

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

    func load() {
        guard Self.isEnabled else {
            snapshot = PermissionSnapshot(orgRoles: [:], teamRoles: [:], isDeveloper: true)
            isLoaded = true
            return
        }
        loadTask?.cancel()
        loadTask = Task { await _load() }
    }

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

        let dev = user.role == .developer

        var orgRoles: [UUID: OrgRole] = [:]
        var teamRoles: [UUID: TeamRole] = [:]

        do {
            let memberships = try await Store.shared.memberships(userId: user.id)
            for member in memberships {
                orgRoles[member.orgId] = member.role
            }
        } catch {
            #if DEBUG
            print("[PermissionEngine] org roles load failed: \(error)")
            #endif
        }

        do {
            let edges = try await Store.shared.edges(
                subjectId: user.id,
                predicate: .memberOf,
                activeOnly: true
            )
            for edge in edges {
                let role = edge.meta.string("role").flatMap(TeamRole.init(rawValue:)) ?? .member
                teamRoles[edge.targetId] = role
            }
        } catch {
            #if DEBUG
            print("[PermissionEngine] team roles load failed: \(error)")
            #endif
        }

        guard !Task.isCancelled else { return }

        snapshot = PermissionSnapshot(orgRoles: orgRoles, teamRoles: teamRoles, isDeveloper: dev)
        isLoaded = true
    }

    // MARK: - Role mutations

    func setOrgRole(_ role: OrgRole, for userId: UUID, in companyId: UUID) async throws {
        guard Self.isEnabled else { return }
        try await Store.shared.updateMemberRole(orgId: companyId, userId: userId, role: role)

        load()
    }

    func setTeamRole(_ role: TeamRole, for userId: UUID, in teamId: UUID) async throws {
        guard Self.isEnabled else { return }
        let membershipEdges = try await Store.shared.edges(
            subjectId: userId,
            targetId: teamId,
            predicate: .memberOf,
            activeOnly: true
        )
        guard let edge = membershipEdges.first else { return }
        try await Store.shared.updateEdgeMeta(edge.id, meta: ["role": .string(role.rawValue)])

        load()
    }
}

