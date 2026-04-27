import Foundation
import Combine

// ============================================================================
// PROFILE STATUS VIEW MODEL
// ============================================================================
//
// Single source of truth for the profile work-status + employment cards.
// Fully driven by ``UserLens`` — the view never asks "is this self?"; it
// asks the lens what to render and the VM what data to render with.
//
// Data fan-in (per perspective):
//   - self            → visibleTasks(userId:) + memberships(userId:) + orgs
//   - sameOrg         → tasksAssignedToUser(userId:orgId:) + that one org
//   - crossOrgConn.   → declared employer text only (no graph access)
//   - discoverable    → nothing (lens hides both sections)
//   - anonymous       → nothing
//
// The live work-session timer (start/stop) lives in ``TaskWorkSessionStore``
// and is rendered directly by the view. This VM only commits to the *task
// list* it knows about; the view cross-references the local timer against it.
// ============================================================================

@MainActor
final class ProfileStatusViewModel: ObservableObject {

    // MARK: - Published render state

    @Published private(set) var isLoading: Bool = false
    @Published private(set) var loadError: String?

    /// Tasks the subject is currently working through (status: `.active` or `.upcoming`).
    /// Sorted by urgency: active first, then by due date, then by created date.
    @Published private(set) var pipeline: [Obj] = []

    /// Current org memberships the subject holds, scoped per ``UserLens.employmentScopeOrgId``.
    /// `Org` is included only when the lookup succeeds — orphan rows degrade to "unknown employer".
    @Published private(set) var currentEmployment: [EmploymentEntry] = []

    /// Past employment. Today this is empty for everyone — `org_member` is not
    /// temporal in the schema (no `left_at`). When the schema grows a leave
    /// timestamp / member-removed event, this VM is the single place to fill it.
    @Published private(set) var pastEmployment: [EmploymentEntry] = []

    // MARK: - Inputs (rebound on perspective / subject change)

    private let subjectId: UUID
    private let viewerId: UUID?
    private var lens: UserLens
    private let store: Store

    // MARK: - Init

    init(
        subjectId: UUID,
        viewerId: UUID?,
        lens: UserLens,
        store: Store = .shared
    ) {
        self.subjectId = subjectId
        self.viewerId = viewerId
        self.lens = lens
        self.store = store
    }

    /// Apply a refreshed lens (e.g. after async perspective resolution upgrades
    /// `discoverable` → `sameOrg`). Triggers a reload only when visibility flips
    /// open something we previously skipped.
    func apply(lens newLens: UserLens) {
        let needsReload =
            (newLens.workStatusVisibility.isShown && !lens.workStatusVisibility.isShown) ||
            (newLens.employmentVisibility.isShown && !lens.employmentVisibility.isShown) ||
            (newLens.employmentScopeOrgId != lens.employmentScopeOrgId) ||
            (newLens.showsAssignedTaskQueue && !lens.showsAssignedTaskQueue)
        lens = newLens
        if needsReload {
            Task { await refresh() }
        }
    }

    // MARK: - Loading

    func refresh() async {
        guard lens.workStatusVisibility.isShown || lens.employmentVisibility.isShown else {
            pipeline = []
            currentEmployment = []
            pastEmployment = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        loadError = nil

        async let taskLoad: Void = loadPipeline()
        async let employmentLoad: Void = loadEmployment()
        _ = await (taskLoad, employmentLoad)
    }

    // MARK: - Pipeline (now / next)

    private func loadPipeline() async {
        guard lens.showsAssignedTaskQueue else {
            pipeline = []
            return
        }

        do {
            let raw: [Obj]
            if lens.isSelf {
                guard let me = viewerId else {
                    pipeline = []
                    return
                }
                raw = try await store.visibleTasks(userId: me, includeCompleted: false, limit: 50)
            } else if let orgId = lens.employmentScopeOrgId {
                raw = try await store.tasksAssignedToUser(
                    userId: subjectId,
                    orgId: orgId,
                    includeCompleted: false,
                    limit: 50
                )
            } else {
                raw = []
            }

            pipeline = Self.rank(raw)
        } catch {
            pipeline = []
            loadError = error.localizedDescription
        }
    }

    /// Active first, then earliest due, then most-recent created. Mirrors
    /// `ActionCardEngine.mostUrgentTask` so the profile and home strip never
    /// disagree about "what are they on".
    private static func rank(_ tasks: [Obj]) -> [Obj] {
        tasks.sorted { lhs, rhs in
            let lActive = lhs.taskStatus == .active
            let rActive = rhs.taskStatus == .active
            if lActive != rActive { return lActive }

            switch (lhs.dueDate, rhs.dueDate) {
            case let (l?, r?): if l != r { return l < r }
            case (_?, nil):    return true
            case (nil, _?):    return false
            case (nil, nil):   break
            }

            return lhs.createdAt > rhs.createdAt
        }
    }

    // MARK: - Employment

    private func loadEmployment() async {
        guard lens.showsCurrentEmployment else {
            currentEmployment = []
            pastEmployment = []
            return
        }

        do {
            var memberships = try await store.memberships(userId: subjectId)

            // sameOrg perspective tunnels everything through the shared org so we
            // never accidentally leak the subject's other tenancies to a co-worker.
            if let scope = lens.employmentScopeOrgId {
                memberships = memberships.filter { $0.orgId == scope }
            }

            // Personal workspaces ("personal-…" slug) are scratch space, not employment.
            let orgs = try await store.orgs()
            let orgMap = Dictionary(uniqueKeysWithValues: orgs.map { ($0.id, $0) })

            let entries: [EmploymentEntry] = memberships.compactMap { membership in
                let org = orgMap[membership.orgId]
                if let org, org.slug.hasPrefix("personal-") { return nil }
                return EmploymentEntry(
                    membershipId: membership.id,
                    orgId: membership.orgId,
                    orgName: org?.name ?? "Unknown organization",
                    orgImageUrl: org?.imageUrl,
                    role: membership.role,
                    joinedAt: membership.joinedAt,
                    leftAt: nil
                )
            }
            .sorted { $0.joinedAt > $1.joinedAt }

            currentEmployment = entries
            // Past employment requires a temporal `org_member` (left_at column or
            // member-removed events). Until then, history mirrors current.
            pastEmployment = lens.showsEmploymentHistory ? [] : []
        } catch {
            currentEmployment = []
            pastEmployment = []
            loadError = error.localizedDescription
        }
    }
}

// MARK: - Models

struct EmploymentEntry: Identifiable, Hashable {
    let membershipId: UUID
    let orgId: UUID
    let orgName: String
    let orgImageUrl: String?
    let role: OrgRole
    let joinedAt: Date
    /// Reserved for when `org_member` becomes temporal — `nil` today.
    let leftAt: Date?

    var id: UUID { membershipId }
    var isCurrent: Bool { leftAt == nil }
}
