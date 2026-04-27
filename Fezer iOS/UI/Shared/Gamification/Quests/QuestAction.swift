import Foundation
import SwiftUI

// MARK: - Quest action
//
// Each quest carries the *exact thing the user can do right now* to make progress.
// Tapping the action button on a quest row does two things:
//   1. Files an intent on `QuestActionRouter`.
//   2. Dismisses whatever sheet the quest UI is hosted in (NavigationStack, sheet, etc.).
//
// The first surface that lands after dismissal (typically `HomeView`) reads
// `QuestActionRouter.shared.pendingAction`, dispatches it through the existing presenters
// (`TasksViewPresenter`, `InventoryViewPresenter`, the orb assistant), then clears it.
//
// We do *not* register multiple consumers — exactly one consumer should call `consume()`
// per request to avoid double-routing.

public enum QuestAction: String, Codable, Sendable, Equatable {
    /// Open the tasks list — natural entry point for "complete a task" / "approve a task".
    case openTasks
    /// Open tasks list and prompt the user to start a session on one of them.
    case startWorkSession
    /// Open tasks list — user picks a task to attach a photo proof to.
    case attachProof
    /// Open tasks list — user picks a task to add a substantive comment to.
    case addNote
    /// Open the inspections / inventory surface so the user can submit an inspection.
    case openInspections
    /// Hand off to the AI orb assistant in plan-mode for fast natural-language create.
    case createTask
    /// No-op: passive quest (streak, level milestone). The button is hidden in this case.
    case passive

    public var label: String {
        switch self {
        case .openTasks:        return "Open tasks"
        case .startWorkSession: return "Start session"
        case .attachProof:      return "Add photo"
        case .addNote:          return "Add note"
        case .openInspections:  return "Inspect a tool"
        case .createTask:       return "Create task"
        case .passive:          return ""
        }
    }

    public var icon: String {
        switch self {
        case .openTasks:        return "checklist"
        case .startWorkSession: return "play.circle.fill"
        case .attachProof:      return "camera.fill"
        case .addNote:          return "text.bubble.fill"
        case .openInspections:  return "checkmark.shield.fill"
        case .createTask:       return "plus.circle.fill"
        case .passive:          return ""
        }
    }

    public var hasAction: Bool { self != .passive }
}

// MARK: - Router (single, MainActor-safe)

@MainActor
public final class QuestActionRouter: ObservableObject {
    public static let shared = QuestActionRouter()

    /// Set when a quest UI requests an action. The first surface that lands after the
    /// hosting sheet is dismissed should call `consume()` and dispatch.
    @Published public var pendingAction: QuestAction?

    public func request(_ action: QuestAction) {
        guard action.hasAction else { return }
        pendingAction = action
    }

    /// Returns the pending action and clears it. Idempotent — callers can race safely.
    @discardableResult
    public func consume() -> QuestAction? {
        let a = pendingAction
        pendingAction = nil
        return a
    }
}
