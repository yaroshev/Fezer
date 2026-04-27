import Foundation

/// Home orb quick-intent primers — order matches the intent pill row.
enum OrbHomeIntent: String, CaseIterable, Identifiable, Hashable, Sendable {
    case create
    case plan
    case log
    case find
    case assign
    case update

    var id: String { rawValue }

    var title: String {
        switch self {
        case .create: "Create"
        case .plan: "Plan"
        case .log: "Log"
        case .find: "Find"
        case .assign: "Assign"
        case .update: "Update"
        }
    }

    var systemImage: String {
        switch self {
        case .create: "plus.circle.fill"
        case .plan: "calendar"
        case .log: "exclamationmark.triangle.fill"
        case .find: "magnifyingglass"
        case .assign: "person.crop.circle.badge.plus"
        case .update: "arrow.triangle.2.circlepath"
        }
    }

    /// Short line for the morphed action card while waiting for speech.
    var proposalHeadline: String {
        switch self {
        case .create: "New creation"
        case .plan: "Planning proposal"
        case .log: "Issue capture"
        case .find: "Search query"
        case .assign: "Assignment proposal"
        case .update: "Mutation preview"
        }
    }

    var proposalSubtitle: String {
        switch self {
        case .create: "Describe what to add — we’ll draft it."
        case .plan: "Outline steps or timing from voice."
        case .log: "Capture what happened on-site."
        case .find: "Ask in plain language."
        case .assign: "Say who should own this."
        case .update: "Describe what should change."
        }
    }
}
