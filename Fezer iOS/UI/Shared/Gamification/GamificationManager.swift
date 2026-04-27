import Foundation
import SwiftUI

/// Single source of truth for all XP / streak / rank state on the device.
///
/// Hero Wars–level retention pillars encoded:
///   • Infinite progression — `XPCurve` is unbounded with controlled slowdown.
///   • Variable rewards    — deterministic rarity spikes on completions.
///   • Difficulty scaling  — multiplier on estimated hours.
///   • Status & identity   — `Rank.forLevel` + visible level on the home pill.
///   • Social pressure     — `LeaderboardService` ranks scoped by period.
///   • Sunk cost           — streak + lifetime action days persist forever.
///   • Short sessions      — every hook is fire-and-forget; toast fades in <2s.
///
/// Anti-abuse: the ledger refuses duplicates by `(kind, signature)`. Approval-class events
/// are weighted ~2.5× higher than self-completion. Hours are capped per session. Rarity is
/// deterministic (replays produce the same outcome).
@MainActor
final class GamificationManager: ObservableObject {
    static let shared = GamificationManager()

    @Published private(set) var snapshot: GamificationSnapshot = .empty
    /// Most recent ledger entry — used for transient toasts. Listeners can debounce.
    @Published private(set) var lastEvent: PointsLedgerEntry?
    /// Set when a level-up crossed during the most recent record. Cleared on consume.
    @Published var pendingLevelUp: LevelUpEvent?

    let ledger: PointsLedgerService
    let quests: QuestService
    private let scoring: PointsScoringEngine
    private(set) var streakState: StreakState = .empty
    private var currentUserKey: String?
    /// Re-entrancy guard: quest auto-claim itself records `.questCompleted` events
    /// which would otherwise re-trigger the loop.
    private var inQuestClaimPass: Bool = false

    private init() {
        self.ledger = PointsLedgerService()
        self.scoring = PointsScoringEngine(ledger: ledger)
        self.quests = QuestService(ledger: ledger)
        if let user = AuthManager.shared.currentUser {
            setAuthenticatedUser(user.id)
        }
    }

    /// Live quest progress for the current user. Cheap — read on demand from views.
    func questProgress() -> [QuestProgress] {
        guard let key = currentUserKey else { return [] }
        return quests.allProgress(
            for: key,
            streakDays: streakState.current,
            level: snapshot.level
        )
    }

    // MARK: - Compatibility (legacy callers)

    /// Total XP for the active user. Old name kept; `snapshot.totalXP` is the new path.
    var totalPoints: Int { snapshot.totalXP }

    func totalPoints(for userId: UUID) -> Int {
        ledger.userScore(userKey: userId.uuidString)
    }

    func refresh() { recompute() }

    // MARK: - Lifecycle

    func setAuthenticatedUser(_ userId: UUID?) {
        guard let userId else {
            currentUserKey = nil
            streakState = .empty
            snapshot = .empty
            return
        }
        let key = userId.uuidString
        currentUserKey = key
        loadFromDisk(for: key)
        streakState = StreakService.decayed(state: streakState, at: Date())
        recompute()
        recordFirstLoginIfNeeded()
        // Backfill: legacy ledgers (pre-quest era) get a one-shot sweep that pays out
        // any quests already satisfied by historical activity. Idempotent.
        claimMatureQuestsIfNeeded()
    }

    func recordFirstLoginIfNeeded() {
        guard let key = currentUserKey else { return }
        if ledger.hasReceivedOneTimeAward(userKey: key, kind: .firstLogin) { return }
        record(.init(
            kind: .firstLogin,
            userKey: key,
            sourceKey: "user.\(key).firstLogin"
        ))
    }

    // MARK: - Public hooks (each ties to a real, verifiable action)

    /// Self-closed task (creator closes own task). Lower trust weight.
    /// Pass `estimatedHours` when known to drive difficulty multiplier.
    func recordTaskCompletedSelf(taskId: UUID, taskTitle: String? = nil, estimatedHours: Double? = nil, hasPhotoProof: Bool = false, hasComment: Bool = false) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .taskCompletedSelf,
            userKey: key,
            sourceKey: "task.completion.\(taskId.uuidString)",
            detail: taskTitle,
            estimatedHours: estimatedHours,
            approvalKind: .selfOnly,
            hasPhoto: hasPhotoProof,
            hasComment: hasComment,
            streakDays: streakState.current
        ))
    }

    /// Assignee marked the task done — pending creator review.
    func recordTaskSubmittedForApproval(taskId: UUID, taskTitle: String? = nil) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .taskSubmittedForApproval,
            userKey: key,
            sourceKey: "task.submitted.\(taskId.uuidString)",
            detail: taskTitle,
            streakDays: streakState.current
        ))
    }

    /// Creator confirms an external completion → pay the *closer* the big bonus.
    func recordTaskCompletionApproved(taskId: UUID, closerUserId: UUID, taskTitle: String? = nil, estimatedHours: Double? = nil, hasPhotoProof: Bool = false, hasComment: Bool = false) {
        let key = closerUserId.uuidString
        // Use closer's streak if it's the active user, else pass 0 (unknown peer streak).
        let streakDays = (key == currentUserKey) ? streakState.current : 0
        record(.init(
            kind: .taskCompletionApproved,
            userKey: key,
            sourceKey: "task.approved.\(taskId.uuidString)",
            detail: taskTitle,
            estimatedHours: estimatedHours,
            approvalKind: .creatorVerified,
            hasPhoto: hasPhotoProof,
            hasComment: hasComment,
            streakDays: streakDays
        ))
    }

    /// Creator bounced a completion request — small penalty + reset streak's daily increment.
    func recordTaskCompletionRejected(taskId: UUID, closerUserId: UUID) {
        let key = closerUserId.uuidString
        record(.init(
            kind: .taskCompletionRejected,
            userKey: key,
            sourceKey: "task.rejected.\(taskId.uuidString)"
        ))
    }

    /// Photo or file proof attached to a task.
    func recordProofAttached(taskId: UUID, photoUrl: String? = nil) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .proofAttached,
            userKey: key,
            sourceKey: "task.proof.\(taskId.uuidString).\(photoUrl ?? UUID().uuidString)",
            detail: nil,
            streakDays: streakState.current
        ))
    }

    /// Logged a work session with hours.
    func recordWorkSessionLogged(taskId: UUID, sessionId: String? = nil, hours: Double, taskTitle: String? = nil) {
        guard let key = currentUserKey else { return }
        let session = sessionId ?? UUID().uuidString
        record(.init(
            kind: .workSessionLogged,
            userKey: key,
            sourceKey: "task.session.\(taskId.uuidString).\(session)",
            detail: taskTitle,
            streakDays: streakState.current,
            hours: hours
        ))
    }

    /// Substantive task comment (the caller decides "substantive" — e.g. > 12 chars).
    func recordCommentary(taskId: UUID, eventId: UUID, taskTitle: String? = nil) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .commentary,
            userKey: key,
            sourceKey: "task.comment.\(eventId.uuidString)",
            detail: taskTitle,
            streakDays: streakState.current
        ))
    }

    /// Tool inspection submitted.
    func recordInspectionCompleted(toolId: UUID, inspectionId: UUID, toolName: String? = nil) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .inspectionCompleted,
            userKey: key,
            sourceKey: "inspection.\(inspectionId.uuidString)",
            detail: toolName,
            streakDays: streakState.current
        ))
    }

    /// Foreman confirmed the user's presence on a shift.
    func recordPresenceConfirmed(shiftId: UUID, userId: UUID) {
        let key = userId.uuidString
        let streakDays = (key == currentUserKey) ? streakState.current : 0
        record(.init(
            kind: .presenceConfirmed,
            userKey: key,
            sourceKey: "shift.\(shiftId.uuidString).presence",
            streakDays: streakDays
        ))
    }

    // MARK: - Backward-compat shims (older call sites)

    func recordTaskCompleted(taskTitle: String? = nil) {
        // Best-effort: emit a synthetic source key so we don't double-count if the real
        // hook fires later. Older callers don't pass the task id.
        guard currentUserKey != nil else { return }
        let synthetic = UUID()
        recordTaskCompletedSelf(taskId: synthetic, taskTitle: taskTitle)
    }

    func recordThumbsUp(from: String? = nil) {
        guard let key = currentUserKey else { return }
        record(.init(
            kind: .receivedThumbsUp,
            userKey: key,
            sourceKey: "thumbs.\(from ?? UUID().uuidString).\(Date().timeIntervalSince1970)"
        ))
    }

    // MARK: - Engine entrypoint

    private func record(_ inputs: XPInputs) {
        let levelBefore = snapshot.level
        guard let entry = scoring.record(inputs) else { return }

        // Streak only ticks on *real execution* (not bonus events).
        if Self.streakAdvances(kind: entry.event.kind), entry.event.userKey == currentUserKey {
            advanceStreak(at: entry.event.occurredAt)
        }

        // Daily-target bonus: fire once when the threshold is crossed.
        maybeAwardDailyTargetBonus()

        persist()
        recompute()

        if entry.pointsAwarded != 0 {
            lastEvent = entry
        }

        let levelAfter = snapshot.level
        if levelAfter > levelBefore {
            pendingLevelUp = LevelUpEvent(
                fromLevel: levelBefore,
                toLevel: levelAfter,
                rank: Rank.forLevel(levelAfter)
            )
        }

        // After every real action, sweep the quest catalog and pay any newly-met quests.
        // Idempotent via signed sourceKey — same period, same quest, never pays twice.
        claimMatureQuestsIfNeeded()
    }

    private func claimMatureQuestsIfNeeded() {
        guard !inQuestClaimPass, let key = currentUserKey else { return }
        inQuestClaimPass = true
        defer { inQuestClaimPass = false }

        // Re-evaluate after each claim — clearing one quest can satisfy another
        // (e.g. "warm-up" + "triple play" both clear on the same verified action,
        // a quest payout can also push the user past a level-based mastery threshold).
        var safety = 0
        let limit = QuestCatalog.shared.all.count + 4
        while safety < limit {
            safety += 1
            let due = quests.unclaimedComplete(
                for: key,
                streakDays: streakState.current,
                level: snapshot.level
            )
            guard let next = due.first else { return }

            // Re-enter `record(...)` so the toast/level-up/persist machinery fires
            // for the quest payout itself. The re-entrancy guard short-circuits the
            // recursive sweep — we only loop here, not down the call stack.
            record(.init(
                kind: .questCompleted,
                userKey: key,
                sourceKey: next.claimSourceKey,
                detail: next.quest.title,
                questRewardXP: next.quest.rewardXP
            ))
        }
    }

    private func advanceStreak(at date: Date) {
        let result = StreakService.register(action: date, state: streakState)
        streakState = result.state
        switch result.outcome {
        case .milestoneReached(let days):
            // Self-record the milestone bonus on the same user.
            guard let key = currentUserKey else { return }
            _ = scoring.record(.init(
                kind: .streakMilestone,
                userKey: key,
                sourceKey: "streak.milestone.\(days)",
                detail: "\(days) days",
                milestoneDays: days
            ))
        default: break
        }
    }

    private func maybeAwardDailyTargetBonus() {
        guard let key = currentUserKey else { return }
        let hits = ledger.dailyTargetHits(for: key)
        guard hits == PointsLedgerService.dailyTarget else { return }
        let day = Calendar.current.startOfDay(for: Date())
        _ = scoring.record(.init(
            kind: .dailyTargetHit,
            userKey: key,
            sourceKey: "daily.target.\(Int(day.timeIntervalSince1970))",
            streakDays: streakState.current
        ))
    }

    private static func streakAdvances(kind: XPEventKind) -> Bool {
        switch kind {
        case .taskCompletedSelf,
             .taskCompletionApproved,
             .taskSubmittedForApproval,
             .inspectionCompleted,
             .workSessionLogged,
             .proofAttached,
             .presenceConfirmed,
             .commentary:
            return true
        default:
            return false
        }
    }

    private func recompute() {
        guard let key = currentUserKey else {
            snapshot = .empty
            return
        }
        let totalXP = ledger.userScore(userKey: key)
        let inputs = ledger.reliabilityInputs(for: key, streakDays: streakState.current)
        let reliability = ReliabilityService.score(inputs)
        let dailyHits = ledger.dailyTargetHits(for: key)
        let lastAt = ledger.ledger(for: key).first?.event.occurredAt
        snapshot = GamificationSnapshot(
            totalXP: totalXP,
            streakDays: streakState.current,
            bestStreakDays: streakState.best,
            reliability: reliability,
            dailyTargetHits: dailyHits,
            dailyTarget: PointsLedgerService.dailyTarget,
            lastActionAt: lastAt
        )
    }

    // MARK: - Persistence

    private let ledgerPrefix = "gamification.ledger.v1."
    private let streakPrefix = "gamification.streak.v1."

    private func persist() {
        guard let key = currentUserKey else { return }
        let entries = ledger.ledger(for: key)
        let dto = entries.map { CodableLedgerEntry(from: $0) }
        if let data = try? JSONEncoder().encode(dto) {
            UserDefaults.standard.set(data, forKey: ledgerPrefix + key)
        }
        if let data = try? JSONEncoder().encode(CodableStreakState(streakState)) {
            UserDefaults.standard.set(data, forKey: streakPrefix + key)
        }
    }

    private func loadFromDisk(for key: String) {
        if !ledger.ledger(for: key).isEmpty {
            // Only seed once per user per launch.
        } else if let data = UserDefaults.standard.data(forKey: ledgerPrefix + key),
                  let arr = try? JSONDecoder().decode([CodableLedgerEntry].self, from: data) {
            ledger.seed(arr.map { $0.toLedgerEntry() })
        }
        if let data = UserDefaults.standard.data(forKey: streakPrefix + key),
           let dto = try? JSONDecoder().decode(CodableStreakState.self, from: data) {
            streakState = dto.toState()
        } else {
            streakState = .empty
        }
    }
}

struct LevelUpEvent: Equatable {
    let fromLevel: Int
    let toLevel: Int
    let rank: Rank
}
