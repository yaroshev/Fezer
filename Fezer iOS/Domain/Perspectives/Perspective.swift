import Foundation

// ============================================================================
// PERSPECTIVE — viewer's relationship to a subject entity
// ============================================================================
//
// A `Perspective` is the answer to: "Who am I, relative to *this thing*?"
//
// It is NEVER persisted. It is always derived from existing graph state
// (auth + org_member + relationship edges).  Per the Constitution: UI =
// views on the graph, not truth.
//
// One perspective enum per subject type:
//   - `UserPerspective`   subject = User
//   - `OrgPerspective`    subject = Org / Company   (future)
//   - `ProjectPerspective` subject = Project        (future)
//   - …
//
// The `Lens` derived from a perspective is the immutable render spec the
// view binds to.  Views stop asking "am I the owner?"; they ask the lens
// "what should this section look like?".
//
// Perspective ≠ Permission.
//   Perspective = identity / relationship   ("who am I to this thing")
//   Permission  = capability                ("can I do action X here")
// Lenses fold both into a single render spec.
// ============================================================================

/// A viewer's relationship to a subject. Mutually exclusive cases per
/// concrete enum (precedence is documented per type).
protocol Perspective: Hashable, Sendable {
    associatedtype Subject
}

/// Visibility of a single field within a section.
///
/// `partial` enables future coarsening (e.g. show DOB year only to org-mates,
/// full date to self). Today, lenses use only `full` and `hidden` — `partial`
/// is reserved so callers can grow into it without enum migration.
enum FieldVisibility: Hashable, Sendable {
    case full
    case partial
    case hidden

    /// True for `full` and `partial`; false for `hidden`. Convenience for
    /// `if lens.dobVisibility.isShown { … }` style checks.
    var isShown: Bool { self != .hidden }
}

/// Whether a field/section should render edit affordances.
enum EditAffordance: Hashable, Sendable {
    case editable
    case readOnly

    var isEditable: Bool { self == .editable }
}
