import Foundation

// ============================================================================
// TASK ACCESSORS — Typed read helpers on EventRecord and ObjectRecord
// for task-specific payload / meta fields used by the UI.
// ============================================================================

// MARK: - EventRecord task payload accessors

extension EventRecord {

    var updateDisplay: FezerTaskUpdateType? {
        switch V2EventType(rawValue: type) {
        case .comment:      return .comment
        case .statusChange: return .statusChange
        case .assignment:   return .assignment
        case .completion:   return .completion
        case .hoursLogged:
            if payload.string("update_type") == "work_session" { return .workSession }
            return .progress
        case .photoAdded:   return .photo
        default:
            if let raw = payload.string("update_type") {
                return FezerTaskUpdateType(rawValue: raw)
            }
            return nil
        }
    }

    var content: String? { payload.string("content") }
    var oldValue: String? { payload.string("old_value") }
    var newValue: String? { payload.string("new_value") }
    var photoUrl: String? { payload.string("photo_url") }
    var hoursLoggedValue: Double? { payload.double("hours_logged") }
    var actorIdForChat: UUID? { actorId }

    /// Comment emitted when someone starts a timed work session (`WorkSessionCoordinator.beginSession`).
    var isWorkSessionStartComment: Bool {
        guard V2EventType(rawValue: type) == .comment else { return false }
        return payload.bool("work_session_start") == true
    }

    var workSessionStartNumber: Int? { payload.int("session_number") }
}

// MARK: - ObjectRecord task type accessors

extension ObjectRecord {

    var taskPriority: FezerTaskPriority {
        FezerTaskPriority(rawValue: priority ?? "medium") ?? .medium
    }

    var taskStatus: FezerTaskStatus {
        FezerTaskStatus(rawValue: status) ?? FezerTaskStatus.fromLegacyStatus(status)
    }

    var assignedFullName: String? {
        get { meta.string("assigned_full_name") }
        set { meta.put("assigned_full_name", .from(newValue)) }
    }

    var creatorFullName: String? {
        get { meta.string("creator_full_name") }
        set { meta.put("creator_full_name", .from(newValue)) }
    }

    var locationName: String? {
        get { meta.string("location_name") }
        set { meta.put("location_name", .from(newValue)) }
    }

    var locationCode: String? {
        get { meta.string("location_code") }
        set { meta.put("location_code", .from(newValue)) }
    }

    var locationTypeName: String? {
        get { meta.string("location_type_name") }
        set { meta.put("location_type_name", .from(newValue)) }
    }

    var locationPath: String? {
        get { meta.string("location_path") }
        set { meta.put("location_path", .from(newValue)) }
    }

    /// Set when a non-creator marks the task complete — creator must confirm (`status` → `pending_completion_review`).
    var completionReviewRequestedBy: UUID? {
        get { meta.uuid("completion_review_requested_by") }
        set { meta.put("completion_review_requested_by", .from(newValue)) }
    }

    var categoryColor: String? {
        get { meta.string("category_color") ?? meta.string("color") }
        set { meta.put("category_color", .from(newValue)) }
    }

    var categoryIcon: String? {
        get { meta.string("category_icon") ?? meta.string("icon") }
        set { meta.put("category_icon", .from(newValue)) }
    }
}
