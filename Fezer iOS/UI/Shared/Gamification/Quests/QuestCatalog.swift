import Foundation

/// Curated initial quest list. Tuned for low-friction wins (daily) → habit (weekly) →
/// long-tail prestige (lifetime). Keep this list short; quest fatigue kills the loop.
///
/// To tune economy: changing `rewardXP` here is the only knob. Progress math is
/// deterministic from the ledger — no migrations needed.
public struct QuestCatalog {
    public static let shared = QuestCatalog()
    public init() {}

    public var all: [Quest] {
        daily + weekly + lifetime
    }

    // MARK: Daily — quick wins, reset every calendar day

    public var daily: [Quest] {
        [
            Quest(
                id: "daily.warmup",
                title: "Warm-up",
                detail: "Earn your first verified action of the day.",
                icon: "sun.max.fill",
                cadence: .daily,
                trigger: .ledgerCount(kinds: Self.verifiedActionKinds, target: 1),
                rewardXP: 10,
                action: .openTasks
            ),
            Quest(
                id: "daily.triple",
                title: "Triple play",
                detail: "Stack 3 verified actions today.",
                icon: "target",
                cadence: .daily,
                trigger: .ledgerCount(kinds: Self.verifiedActionKinds, target: 3),
                rewardXP: 25,
                action: .openTasks
            ),
            Quest(
                id: "daily.proof",
                title: "Document the work",
                detail: "Attach a photo or file as proof.",
                icon: "camera.viewfinder",
                cadence: .daily,
                trigger: .ledgerCount(kinds: [.proofAttached], target: 1),
                rewardXP: 12,
                action: .attachProof
            ),
            Quest(
                id: "daily.session",
                title: "Hands on",
                detail: "Log a work session today.",
                icon: "clock.fill",
                cadence: .daily,
                trigger: .ledgerCount(kinds: [.workSessionLogged], target: 1),
                rewardXP: 12,
                action: .startWorkSession
            ),
        ]
    }

    // MARK: Weekly — sustained engagement, ISO week aligned

    public var weekly: [Quest] {
        [
            Quest(
                id: "weekly.closer",
                title: "Closer",
                detail: "Get 3 completions approved this week.",
                icon: "seal.fill",
                cadence: .weekly,
                trigger: .ledgerCount(kinds: [.taskCompletionApproved], target: 3),
                rewardXP: 80,
                action: .openTasks
            ),
            Quest(
                id: "weekly.inspector",
                title: "Inspector",
                detail: "Submit 2 inspections this week.",
                icon: "checkmark.shield.fill",
                cadence: .weekly,
                trigger: .ledgerCount(kinds: [.inspectionCompleted], target: 2),
                rewardXP: 60,
                action: .openInspections
            ),
            Quest(
                id: "weekly.streak5",
                title: "Streak builder",
                detail: "Reach a 5-day streak.",
                icon: "flame.fill",
                cadence: .weekly,
                trigger: .streakReaches(days: 5),
                rewardXP: 75,
                action: .passive
            ),
            Quest(
                id: "weekly.reporter",
                title: "Field reporter",
                detail: "Add 5 substantive notes this week.",
                icon: "text.bubble.fill",
                cadence: .weekly,
                trigger: .ledgerCount(kinds: [.commentary], target: 5),
                rewardXP: 35,
                action: .addNote
            ),
            Quest(
                id: "weekly.proof.rich",
                title: "Receipts",
                detail: "Log 4 photo proofs this week.",
                icon: "photo.on.rectangle.angled",
                cadence: .weekly,
                trigger: .ledgerCount(kinds: [.proofAttached], target: 4),
                rewardXP: 45,
                action: .attachProof
            ),
        ]
    }

    // MARK: Mastery — lifetime achievements, one-time payouts

    public var lifetime: [Quest] {
        [
            Quest(
                id: "mastery.first.completion",
                title: "First steps",
                detail: "Complete your first task.",
                icon: "figure.walk",
                cadence: .lifetime,
                trigger: .approvedTasks(target: 1),
                rewardXP: 30,
                action: .createTask
            ),
            Quest(
                id: "mastery.level10",
                title: "Field veteran",
                detail: "Reach level 10.",
                icon: "rosette",
                cadence: .lifetime,
                trigger: .levelReaches(level: 10),
                rewardXP: 250,
                action: .passive
            ),
            Quest(
                id: "mastery.level25",
                title: "Specialist",
                detail: "Reach level 25.",
                icon: "star.circle.fill",
                cadence: .lifetime,
                trigger: .levelReaches(level: 25),
                rewardXP: 750,
                action: .passive
            ),
            Quest(
                id: "mastery.approvals.25",
                title: "Approval magnet",
                detail: "Earn 25 approved completions.",
                icon: "checkmark.seal.fill",
                cadence: .lifetime,
                trigger: .ledgerCount(kinds: [.taskCompletionApproved], target: 25),
                rewardXP: 600,
                action: .openTasks
            ),
            Quest(
                id: "mastery.streak30",
                title: "Iron streak",
                detail: "Hold a 30-day streak.",
                icon: "flame.circle.fill",
                cadence: .lifetime,
                trigger: .streakReaches(days: 30),
                rewardXP: 750,
                action: .passive
            ),
            Quest(
                id: "mastery.inspections.50",
                title: "Inspection pro",
                detail: "Submit 50 tool inspections.",
                icon: "shield.lefthalf.filled",
                cadence: .lifetime,
                trigger: .ledgerCount(kinds: [.inspectionCompleted], target: 50),
                rewardXP: 1200,
                action: .openInspections
            ),
            Quest(
                id: "mastery.hours.100",
                title: "Hundred hours",
                detail: "Log 100 hours of verified work sessions.",
                icon: "hourglass",
                cadence: .lifetime,
                trigger: .loggedHours(target: 100),
                rewardXP: 1000,
                action: .startWorkSession
            ),
        ]
    }

    // MARK: Helpers

    /// XP-bearing kinds that count as a "verified action" — same set the daily target
    /// already uses, kept here so the catalog is self-describing.
    public static let verifiedActionKinds: Set<XPEventKind> = [
        .taskCompletedSelf,
        .taskCompletionApproved,
        .inspectionCompleted,
        .workSessionLogged,
        .proofAttached,
        .presenceConfirmed,
    ]
}
