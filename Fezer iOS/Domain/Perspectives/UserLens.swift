import Foundation

// ============================================================================
// USER LENS — render spec for a `User` profile
// ============================================================================
//
// Folds (`UserPerspective` × `UserConnectionState` × `PermissionSnapshot`)
// into an immutable struct that the profile view binds to.
//
// Views never branch on perspective directly. They ask the lens:
//   - lens.section(.contact).visibility
//   - lens.section(.emergency).editAffordance
//   - lens.primaryAction
//
// First production cut intentionally mirrors today's `ProfileView` behavior
// (self vs. other only, with the connection section appearing for any other
// signed-in viewer). Adding richer behavior for sameOrg / crossOrgConnected
// is now an isolated change to `UserLens.from(perspective:…)`, not a rewrite
// of the view.
// ============================================================================

/// Logical sections on a user profile page.
enum UserProfileSection: Hashable, CaseIterable, Sendable {
    case header
    case connection
    /// Live work state: active timer, current/next task. Lens-driven via ``UserLens.workStatusVisibility``.
    case workStatus
    /// Current employer(s) + employment history. Lens-driven via ``UserLens.employmentVisibility``.
    case employment
    /// Worker credentials / profile documents stored as v2 attachment objects.
    case credentials
    case basic           // first/last name, DOB, bio
    case contact         // email, phone, emergency contacts
    case emergency       // emergency contacts subsection (gated separately)
    case professional    // company, department, position, start date
    case score           // gamification points
}

/// The single primary call-to-action surfaced on the profile.
/// Mutually exclusive — at most one renders at a time.
enum UserProfileAction: Hashable, Sendable {
    /// Self-edit: the toolbar Save+Settings combo.
    case editProfile
    /// Other user, no relationship yet.
    case sendConnectionRequest
    /// Already sent — show "Request sent" pill.
    case showRequestSent
    /// They sent us a request — accept/decline UI.
    case respondIncoming
    /// Connected — show "Connected" pill.
    case showConnected
    /// Nothing actionable (e.g. anonymous viewer).
    case none
}

// MARK: - UserLens

struct UserLens: Hashable, Sendable {

    // MARK: - Identity / origin

    /// The perspective this lens was derived from. Useful for analytics + tests.
    let perspective: UserPerspective

    // MARK: - Section visibility / edit

    private let sectionVisibility: [UserProfileSection: FieldVisibility]
    private let sectionEdit: [UserProfileSection: EditAffordance]

    // MARK: - Field-level visibility (within otherwise-shown sections)

    let dobVisibility: FieldVisibility
    let phoneVisibility: FieldVisibility
    let emergencyVisibility: FieldVisibility
    let scoreVisibility: FieldVisibility

    // MARK: - Work status (live session + now/next task)

    /// Whole work-status section visibility. `.hidden` collapses the card entirely.
    let workStatusVisibility: FieldVisibility
    /// Surface the **local** in-flight work timer (`TaskWorkSessionStore`). Self-only — no remote signal.
    let showsLiveWorkSession: Bool
    /// Show "Now / Next" assigned-task queue. For self uses `visibleTasks`; for sameOrg uses `tasksAssignedToUser` scoped to the shared org.
    let showsAssignedTaskQueue: Bool

    // MARK: - Employment (current + history)

    /// Whole employment section visibility.
    let employmentVisibility: FieldVisibility
    /// Show the list of current org memberships (employers).
    let showsCurrentEmployment: Bool
    /// Show the time-ordered employment history. Today: derived from `org_member.joined_at` only — true history (left dates) requires a schema upgrade.
    let showsEmploymentHistory: Bool
    /// When non-nil, restrict employment data to a single shared org (the perspective tunnel) instead of all of the subject's memberships.
    let employmentScopeOrgId: UUID?

    // MARK: - Chrome / actions

    let primaryAction: UserProfileAction
    let showsAvatarCameraButton: Bool
    let showsSettingsButton: Bool
    let showsScoreLeaderboardEntry: Bool
    let allowsAvatarUpload: Bool

    // MARK: - Convenience

    /// True when viewer == subject. Cached from perspective for cheap reads.
    var isSelf: Bool { perspective.isSelf }

    func visibility(of section: UserProfileSection) -> FieldVisibility {
        sectionVisibility[section] ?? .full
    }

    func editAffordance(for section: UserProfileSection) -> EditAffordance {
        sectionEdit[section] ?? .readOnly
    }

    func isEditable(_ section: UserProfileSection) -> Bool {
        editAffordance(for: section).isEditable
    }

    func isVisible(_ section: UserProfileSection) -> Bool {
        visibility(of: section).isShown
    }
}

// MARK: - Factory

extension UserLens {
    /// Compute a lens from the three inputs that determine profile rendering.
    ///
    /// `permissions` is accepted for forward compatibility (future per-org
    /// privacy overrides, admin-bypass viewing). Today only `perspective`
    /// and `connectionState` are consulted.
    static func from(
        perspective: UserPerspective,
        connectionState: UserConnectionState,
        permissions: PermissionSnapshot
    ) -> UserLens {
        switch perspective {
        case .self:
            return selfLens(perspective: perspective)

        case .sameOrg(_, let sharedOrgId):
            return sameOrgLens(perspective: perspective, connectionState: connectionState, sharedOrgId: sharedOrgId)

        case .crossOrgConnected:
            return crossOrgConnectedLens(perspective: perspective, connectionState: connectionState)

        case .discoverable:
            return discoverableLens(perspective: perspective, connectionState: connectionState)

        case .anonymous:
            return anonymousLens(perspective: perspective)
        }
    }

    // MARK: - Self

    private static func selfLens(perspective: UserPerspective) -> UserLens {
        UserLens(
            perspective: perspective,
            sectionVisibility: Dictionary(uniqueKeysWithValues:
                UserProfileSection.allCases.map { ($0, .full) }
            ),
            sectionEdit: [
                .header: .editable,
                .connection: .readOnly,
                .workStatus: .readOnly,
                .employment: .readOnly,
                .credentials: .editable,
                .basic: .editable,
                .contact: .editable,
                .emergency: .editable,
                .professional: .editable,
                .score: .readOnly,
            ],
            dobVisibility: .full,
            phoneVisibility: .full,
            emergencyVisibility: .full,
            scoreVisibility: .full,
            workStatusVisibility: .full,
            showsLiveWorkSession: true,
            showsAssignedTaskQueue: true,
            employmentVisibility: .full,
            showsCurrentEmployment: true,
            showsEmploymentHistory: true,
            employmentScopeOrgId: nil,
            primaryAction: .editProfile,
            showsAvatarCameraButton: true,
            showsSettingsButton: true,
            showsScoreLeaderboardEntry: true,
            allowsAvatarUpload: true
        )
    }

    // MARK: - Other perspectives

    /// Co-worker on at least one shared org. Work status is **scoped** to that
    /// shared org — we surface assigned tasks within the tenancy you both share,
    /// and the employer chip only for that org. Live timer is hidden (no remote
    /// presence signal yet). Employment history stays private.
    private static func sameOrgLens(
        perspective: UserPerspective,
        connectionState: UserConnectionState,
        sharedOrgId: UUID
    ) -> UserLens {
        UserLens(
            perspective: perspective,
            sectionVisibility: [
                .header: .full,
                .connection: .full,
                .workStatus: .full,
                .employment: .full,
                .credentials: .full,
                .basic: .full,
                .contact: .full,
                .emergency: .full,
                .professional: .full,
                .score: .full,
            ],
            sectionEdit: readOnlyAllSections,
            dobVisibility: .full,
            phoneVisibility: .full,
            emergencyVisibility: .full,
            scoreVisibility: .full,
            workStatusVisibility: .full,
            showsLiveWorkSession: false,
            showsAssignedTaskQueue: true,
            employmentVisibility: .full,
            showsCurrentEmployment: true,
            showsEmploymentHistory: false,
            employmentScopeOrgId: sharedOrgId,
            primaryAction: action(for: connectionState),
            showsAvatarCameraButton: false,
            showsSettingsButton: false,
            showsScoreLeaderboardEntry: false,
            allowsAvatarUpload: false
        )
    }

    /// Cross-org accepted connection. We have no shared tenancy → no task graph
    /// access. Show the declared employer (from the user record) only; never
    /// surface task queues or membership history.
    private static func crossOrgConnectedLens(
        perspective: UserPerspective,
        connectionState: UserConnectionState
    ) -> UserLens {
        UserLens(
            perspective: perspective,
            sectionVisibility: [
                .header: .full,
                .connection: .full,
                .workStatus: .hidden,
                .employment: .full,
                .credentials: .hidden,
                .basic: .full,
                .contact: .full,
                .emergency: .full,
                .professional: .full,
                .score: .full,
            ],
            sectionEdit: readOnlyAllSections,
            dobVisibility: .full,
            phoneVisibility: .full,
            emergencyVisibility: .full,
            scoreVisibility: .full,
            workStatusVisibility: .hidden,
            showsLiveWorkSession: false,
            showsAssignedTaskQueue: false,
            employmentVisibility: .full,
            showsCurrentEmployment: true,
            showsEmploymentHistory: false,
            employmentScopeOrgId: nil,
            primaryAction: action(for: connectionState),
            showsAvatarCameraButton: false,
            showsSettingsButton: false,
            showsScoreLeaderboardEntry: false,
            allowsAvatarUpload: false
        )
    }

    /// Signed-in viewer with no relationship. Privacy floor: hide work state
    /// and employment data — they'd leak tenancy information to a stranger.
    private static func discoverableLens(
        perspective: UserPerspective,
        connectionState: UserConnectionState
    ) -> UserLens {
        UserLens(
            perspective: perspective,
            sectionVisibility: [
                .header: .full,
                .connection: .full,
                .workStatus: .hidden,
                .employment: .hidden,
                .credentials: .hidden,
                .basic: .full,
                .contact: .full,
                .emergency: .full,
                .professional: .full,
                .score: .full,
            ],
            sectionEdit: readOnlyAllSections,
            dobVisibility: .full,
            phoneVisibility: .full,
            emergencyVisibility: .full,
            scoreVisibility: .full,
            workStatusVisibility: .hidden,
            showsLiveWorkSession: false,
            showsAssignedTaskQueue: false,
            employmentVisibility: .hidden,
            showsCurrentEmployment: false,
            showsEmploymentHistory: false,
            employmentScopeOrgId: nil,
            primaryAction: action(for: connectionState),
            showsAvatarCameraButton: false,
            showsSettingsButton: false,
            showsScoreLeaderboardEntry: false,
            allowsAvatarUpload: false
        )
    }

    // MARK: - Anonymous

    /// Reserved: the app currently requires auth for any profile view, so
    /// this lens is the safe floor — read-only and connection-less.
    private static func anonymousLens(perspective: UserPerspective) -> UserLens {
        UserLens(
            perspective: perspective,
            sectionVisibility: [
                .header: .full,
                .connection: .hidden,
                .workStatus: .hidden,
                .employment: .hidden,
                .credentials: .hidden,
                .basic: .full,
                .contact: .full,
                .emergency: .hidden,
                .professional: .full,
                .score: .hidden,
            ],
            sectionEdit: [:],
            dobVisibility: .hidden,
            phoneVisibility: .hidden,
            emergencyVisibility: .hidden,
            scoreVisibility: .hidden,
            workStatusVisibility: .hidden,
            showsLiveWorkSession: false,
            showsAssignedTaskQueue: false,
            employmentVisibility: .hidden,
            showsCurrentEmployment: false,
            showsEmploymentHistory: false,
            employmentScopeOrgId: nil,
            primaryAction: .none,
            showsAvatarCameraButton: false,
            showsSettingsButton: false,
            showsScoreLeaderboardEntry: false,
            allowsAvatarUpload: false
        )
    }

    // MARK: - Lens helpers

    private static let readOnlyAllSections: [UserProfileSection: EditAffordance] = [
        .header: .readOnly,
        .connection: .readOnly,
        .workStatus: .readOnly,
        .employment: .readOnly,
        .credentials: .readOnly,
        .basic: .readOnly,
        .contact: .readOnly,
        .emergency: .readOnly,
        .professional: .readOnly,
        .score: .readOnly,
    ]

    private static func action(for connectionState: UserConnectionState) -> UserProfileAction {
        switch connectionState {
        case .none:            return .sendConnectionRequest
        case .pendingOutbound: return .showRequestSent
        case .pendingInbound:  return .respondIncoming
        case .connected:       return .showConnected
        }
    }
}

// MARK: - Convenience constructors

extension UserLens {
    /// Synchronous lens for use at view init / from `bootstrap` perspective.
    /// Pulls connection state + permission snapshot from the in-memory
    /// singletons that drive the current `ProfileView`.
    @MainActor
    static func bootstrap(viewer: User?, subject: User) -> UserLens {
        let perspective = UserPerspective.bootstrap(viewer: viewer, subject: subject)
        let connection: UserConnectionState
        if let viewerId = viewer?.id, viewerId != subject.id {
            connection = UserConnectionService.shared.connectionState(
                viewerId: viewerId,
                profileUserId: subject.id
            )
        } else {
            connection = .none
        }
        return .from(
            perspective: perspective,
            connectionState: connection,
            permissions: PermissionEngine.shared.snapshot
        )
    }

    /// Async lens that runs the full `UserPerspective.resolve` graph traversal.
    /// Call from `.task`; use the result to upgrade the bootstrap lens.
    @MainActor
    static func resolve(viewer: User?, subject: User) async -> UserLens {
        let perspective = await UserPerspective.resolve(viewer: viewer, subject: subject)
        let connection: UserConnectionState
        if let viewerId = viewer?.id, viewerId != subject.id {
            connection = UserConnectionService.shared.connectionState(
                viewerId: viewerId,
                profileUserId: subject.id
            )
        } else {
            connection = .none
        }
        return .from(
            perspective: perspective,
            connectionState: connection,
            permissions: PermissionEngine.shared.snapshot
        )
    }
}
