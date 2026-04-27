import Foundation

// MARK: - Rules surface
//
// `PointsRulesCatalog` is now a *display* catalog. The real rules live inside the
// engine (`XPEngine.compute(...)`) — no separate dictionary to drift out of sync.
// The catalog answers "what can a user earn, and how?" for the Rules tab.

public struct PointsRulesCatalog {
    public static let shared = PointsRulesCatalog()
    public init() {}

    public struct Rule: Identifiable {
        public let id: String
        public let title: String
        public let detail: String
        public let icon: String
        public let baseXP: Int
        public let isOneTime: Bool
    }

    public var rules: [Rule] {
        [
            Rule(
                id: "completion-approved",
                title: XPEventKind.taskCompletionApproved.title,
                detail: "When a creator confirms your completion. Highest weight.",
                icon: XPEventKind.taskCompletionApproved.icon,
                baseXP: XPEventKind.taskCompletionApproved.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "task-self",
                title: XPEventKind.taskCompletedSelf.title,
                detail: "Closing your own task. Half-credit until it earns approval.",
                icon: XPEventKind.taskCompletedSelf.icon,
                baseXP: XPEventKind.taskCompletedSelf.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "submitted",
                title: XPEventKind.taskSubmittedForApproval.title,
                detail: "Marked done — pending creator review. Bonus arrives on approval.",
                icon: XPEventKind.taskSubmittedForApproval.icon,
                baseXP: XPEventKind.taskSubmittedForApproval.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "proof",
                title: XPEventKind.proofAttached.title,
                detail: "Photo / file proof on a completion. Capped per task per day.",
                icon: XPEventKind.proofAttached.icon,
                baseXP: XPEventKind.proofAttached.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "session",
                title: XPEventKind.workSessionLogged.title,
                detail: "10 XP per logged hour, capped at 8h per session.",
                icon: XPEventKind.workSessionLogged.icon,
                baseXP: 10,
                isOneTime: false
            ),
            Rule(
                id: "inspection",
                title: XPEventKind.inspectionCompleted.title,
                detail: "Tool inspection submitted with template.",
                icon: XPEventKind.inspectionCompleted.icon,
                baseXP: XPEventKind.inspectionCompleted.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "presence",
                title: XPEventKind.presenceConfirmed.title,
                detail: "Foreman confirmed your presence on a shift.",
                icon: XPEventKind.presenceConfirmed.icon,
                baseXP: XPEventKind.presenceConfirmed.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "comment",
                title: XPEventKind.commentary.title,
                detail: "Substantive task comment (capped per day).",
                icon: XPEventKind.commentary.icon,
                baseXP: XPEventKind.commentary.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "daily-target",
                title: XPEventKind.dailyTargetHit.title,
                detail: "Hit \(PointsLedgerService.dailyTarget)+ verified actions in a day.",
                icon: XPEventKind.dailyTargetHit.icon,
                baseXP: XPEventKind.dailyTargetHit.baseXP,
                isOneTime: false
            ),
            Rule(
                id: "streak",
                title: XPEventKind.streakMilestone.title,
                detail: "Streak milestones: 3, 7, 14, 30, 60, 100, 200, 365 days.",
                icon: XPEventKind.streakMilestone.icon,
                baseXP: 0,
                isOneTime: false
            ),
            Rule(
                id: "rarity",
                title: XPEventKind.raritySpike.title,
                detail: "Rare 2× spike on completions / inspections (~5%).",
                icon: XPEventKind.raritySpike.icon,
                baseXP: 0,
                isOneTime: false
            ),
            Rule(
                id: "first-login",
                title: XPEventKind.firstLogin.title,
                detail: "One-time signup bonus.",
                icon: XPEventKind.firstLogin.icon,
                baseXP: XPEventKind.firstLogin.baseXP,
                isOneTime: true
            ),
        ]
    }

    public struct Multiplier: Identifiable {
        public let id: String
        public let title: String
        public let detail: String
    }

    public var multipliers: [Multiplier] {
        [
            Multiplier(id: "difficulty", title: "Difficulty", detail: "1.0× → 1.8× by estimated hours"),
            Multiplier(id: "approval",   title: "Approval",   detail: "0.6× solo · 1.0× standard · 1.5× creator-verified"),
            Multiplier(id: "proof",      title: "Proof",      detail: "1.25× photo · 1.5× photo + comment"),
            Multiplier(id: "streak",     title: "Streak",     detail: "1.0× → 1.4× as your streak grows"),
            Multiplier(id: "rarity",     title: "Rarity",     detail: "Deterministic 2× spike — same event, same outcome forever"),
        ]
    }
}
