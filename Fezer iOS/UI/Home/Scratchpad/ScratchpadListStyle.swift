import Foundation

/// Visual list style for a scratchpad row (local clipboard only).
///
/// Order matters for older clients: existing values keep their `rawValue`. New cases append.
enum ScratchpadListStyle: String, Codable, CaseIterable, Hashable {
    case bullet
    case dash
    case numbered
    case plain
    case todo
    case heading1
    case heading2
    case heading3
    case quote
    case divider
    case code

    var isTodo: Bool { self == .todo }

    /// Headings + lines that introduce indented children can be collapsed.
    var isHeading: Bool {
        switch self {
        case .heading1, .heading2, .heading3: return true
        default: return false
        }
    }

    /// Style is text-only (a divider has no editable text).
    var hasEditableText: Bool { self != .divider }

    var accessibilityLabel: String {
        switch self {
        case .bullet: return "Bullet line"
        case .dash: return "Dash line"
        case .numbered: return "Numbered line"
        case .plain: return "Body line"
        case .todo: return "To-do line"
        case .heading1: return "Heading 1"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .quote: return "Quote"
        case .divider: return "Divider"
        case .code: return "Code line"
        }
    }
}
