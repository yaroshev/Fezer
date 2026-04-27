import Foundation

// ============================================================================
// USER PERSPECTIVE — viewer's relationship to a `User` profile
// ============================================================================
//
// Resolution precedence (first match wins):
//   1. self                — viewer.id == subject.id
//   2. sameOrg             — at least one org appears in BOTH the viewer's and
//                            the subject's `org_member` rows. The case carries
//                            the viewer's role in the highest-rank shared org
//                            and that org's id.
//   3. crossOrgConnected   — accepted person-to-person connection (no shared
//                            org)
//   4. discoverable        — viewer is signed in, no relationship
//   5. anonymous           — no signed-in viewer
//
// Two entry points:
//   - `bootstrap(viewer:subject:)`  synchronous, uses already-loaded state
//                                    (`AuthManager.currentUser`,
//                                    `PermissionEngine.snapshot`,
//                                    `UserConnectionService.connectionState`).
//                                    Safe to call from view init for an
//                                    instant first-frame lens.
//   - `resolve(viewer:subject:)`    async, traverses the graph to refine —
//                                    e.g. detects shared orgs we couldn't
//                                    know without loading the subject's
//                                    memberships. Call from `.task`.
// ============================================================================

enum UserPerspective: Hashable, Sendable, Perspective {
    typealias Subject = User

    case `self`
    case sameOrg(viewerRole: OrgRole, sharedOrgId: UUID)
    case crossOrgConnected
    case discoverable
    case anonymous

    /// True when viewer == subject. Most-checked branch; cached for cheap reads.
    var isSelf: Bool {
        if case .self = self { return true }
        return false
    }
}

// MARK: - Bootstrap (synchronous, in-memory)

extension UserPerspective {
    /// Fast-path resolution from already-loaded auth + permission snapshot.
    ///
    /// Conservative: when in doubt, returns `.discoverable`.  The async
    /// `resolve` may upgrade to `.sameOrg` once the subject's memberships
    /// are loaded.  Use this at view init to avoid a render flash.
    @MainActor
    static func bootstrap(viewer: User?, subject: User) -> UserPerspective {
        guard let viewer else { return .anonymous }
        if viewer.id == subject.id { return .self }

        // We only know the viewer's org memberships in memory, so we cannot
        // decide `sameOrg` here without a fetch. Fall back to discoverable;
        // the async resolver will upgrade if applicable.
        return .discoverable
    }
}

// MARK: - Async resolution (graph traversal)

extension UserPerspective {
    /// Full resolution. Loads the subject's org memberships and intersects
    /// with the viewer's to detect shared tenancy. Falls back to the
    /// person-to-person connection state for cross-org connections.
    ///
    /// Failures during graph access degrade gracefully to the bootstrap
    /// answer — never throws.
    @MainActor
    static func resolve(viewer: User?, subject: User) async -> UserPerspective {
        guard let viewer else { return .anonymous }
        if viewer.id == subject.id { return .self }

        if let shared = await highestSharedOrg(viewerId: viewer.id, subjectId: subject.id) {
            return .sameOrg(viewerRole: shared.role, sharedOrgId: shared.orgId)
        }

        let connection = UserConnectionService.shared.connectionState(
            viewerId: viewer.id,
            profileUserId: subject.id
        )
        if connection == .connected {
            return .crossOrgConnected
        }

        return .discoverable
    }

    /// Returns the org both users belong to where the **viewer** has the
    /// highest-rank role. Picks deterministically when ranks tie (lowest UUID).
    @MainActor
    private static func highestSharedOrg(
        viewerId: UUID,
        subjectId: UUID
    ) async -> (orgId: UUID, role: OrgRole)? {
        do {
            async let viewerMembershipsTask = Store.shared.memberships(userId: viewerId)
            async let subjectMembershipsTask = Store.shared.memberships(userId: subjectId)
            let (viewerMemberships, subjectMemberships) = try await (
                viewerMembershipsTask, subjectMembershipsTask
            )

            let subjectOrgIds = Set(subjectMemberships.map(\.orgId))
            let candidates = viewerMemberships.filter { subjectOrgIds.contains($0.orgId) }
            guard !candidates.isEmpty else { return nil }

            let best = candidates.max { lhs, rhs in
                if lhs.role.rank != rhs.role.rank { return lhs.role.rank < rhs.role.rank }
                return lhs.orgId.uuidString > rhs.orgId.uuidString
            }
            guard let best else { return nil }
            return (best.orgId, best.role)
        } catch {
            #if DEBUG
            print("[UserPerspective] shared-org lookup failed: \(error)")
            #endif
            return nil
        }
    }
}
