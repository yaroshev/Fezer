import Foundation

/// Which primary panel is visible when the orb sheet is expanded.
enum OrbExpandedSegment: String, CaseIterable, Hashable {
    case plan
    case chat

    var title: String {
        switch self {
        case .plan: return "Action Plan"
        case .chat: return "Chat"
        }
    }

    /// Icon for the **other** segment (circle button switches to that mode).
    var peerSystemImage: String {
        switch self {
        case .plan: return "bubble.left.and.bubble.right.fill"
        case .chat: return "list.bullet.rectangle.fill"
        }
    }
}
