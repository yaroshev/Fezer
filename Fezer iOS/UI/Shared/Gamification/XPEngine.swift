import Foundation

// MARK: - XP curve (infinite progression, controlled slowdown)

/// Quadratic-with-floor level curve. Pure function — same XP always yields same level.
///
/// `xpToReach(level L) = floor(50 * (L - 1) ^ 1.55)`
///
/// Indicative thresholds:
/// L1 → 0, L2 → 50, L5 → 358, L10 → 1655, L20 → 6049, L30 → 14186, L50 → 46350.
public enum XPCurve {
    public static let baseStep: Double = 50
    public static let exponent: Double = 1.55

    public static func xpToReach(level: Int) -> Int {
        guard level > 1 else { return 0 }
        let v = baseStep * pow(Double(level - 1), exponent)
        return Int(v.rounded(.down))
    }

    /// Highest `L` such that `xpToReach(L) <= xp`. Always ≥ 1.
    public static func level(forXP xp: Int) -> Int {
        if xp <= 0 { return 1 }
        var lo = 1
        var hi = 2
        while xpToReach(level: hi) <= xp {
            lo = hi
            hi *= 2
            if hi > 2_000 { break }
        }
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if xpToReach(level: mid) <= xp { lo = mid } else { hi = mid }
        }
        return lo
    }

    /// Progress 0..1 inside the current level.
    public static func progressIntoLevel(forXP xp: Int) -> Double {
        let lvl = level(forXP: xp)
        let lo = xpToReach(level: lvl)
        let hi = xpToReach(level: lvl + 1)
        let span = max(1, hi - lo)
        let into = max(0, xp - lo)
        return min(1.0, Double(into) / Double(span))
    }

    public static func xpRemaining(toNextLevelFor xp: Int) -> Int {
        let lvl = level(forXP: xp)
        return max(0, xpToReach(level: lvl + 1) - xp)
    }
}

// MARK: - Rank tiers (visible identity)

public enum Rank: String, CaseIterable, Sendable {
    case rookie, apprentice, operator_, specialist, lead, captain, master, veteran, legend

    public var title: String {
        switch self {
        case .rookie:     return "Rookie"
        case .apprentice: return "Apprentice"
        case .operator_:  return "Operator"
        case .specialist: return "Specialist"
        case .lead:       return "Lead"
        case .captain:    return "Captain"
        case .master:     return "Master"
        case .veteran:    return "Veteran"
        case .legend:     return "Legend"
        }
    }

    /// Inclusive minimum level for the tier.
    public var minLevel: Int {
        switch self {
        case .rookie:     return 1
        case .apprentice: return 5
        case .operator_:  return 10
        case .specialist: return 15
        case .lead:       return 20
        case .captain:    return 30
        case .master:     return 45
        case .veteran:    return 70
        case .legend:     return 100
        }
    }

    public static func forLevel(_ level: Int) -> Rank {
        var current: Rank = .rookie
        for r in Rank.allCases where level >= r.minLevel { current = r }
        return current
    }

    /// Hex tone — neutral, premium. Pair with white text.
    public var toneHex: String {
        switch self {
        case .rookie:     return "8E8E93"
        case .apprentice: return "5AC8FA"
        case .operator_:  return "0A84FF"
        case .specialist: return "30D158"
        case .lead:       return "BF5AF2"
        case .captain:    return "FF9F0A"
        case .master:     return "FF453A"
        case .veteran:    return "AF52DE"
        case .legend:     return "FFD60A"
        }
    }
}

// MARK: - XP event kinds (single source of truth for what awards XP)

public enum XPEventKind: String, Codable, Sendable, CaseIterable {
    /// One-time onboarding bonus.
    case firstLogin

    /// Self-completed a task (creator closes own task, no approver).
    case taskCompletedSelf
    /// An assignee marks complete; *worth* arrives on `taskCompletionApproved`.
    case taskSubmittedForApproval
    /// Creator confirmed someone else's completion. Awarded to the actor who closed it.
    case taskCompletionApproved
    /// Creator rejects the completion request — clears any pending bonus + nudge.
    case taskCompletionRejected

    /// Photo / file proof attached to a task (capped per task per day).
    case proofAttached
    /// Logged a work session (hours, capped per session).
    case workSessionLogged
    /// Substantive comment on a task (capped per day).
    case commentary

    /// Completed a tool inspection (with template).
    case inspectionCompleted
    /// Foreman-confirmed presence on a shift.
    case presenceConfirmed

    /// Daily streak milestone bonus (3, 7, 14, 30, 60, 100 days).
    case streakMilestone
    /// Hit the daily activity target (3+ verified actions).
    case dailyTargetHit
    /// Quest target reached — reward XP comes from the quest catalog (per-event input).
    case questCompleted
    /// Rare deterministic spike on a qualifying event.
    case raritySpike

    /// Legacy peer thumbs-up (kept for backward compat with older ledgers).
    case receivedThumbsUp

    public var title: String {
        switch self {
        case .firstLogin:               return "Welcome aboard"
        case .taskCompletedSelf:        return "Task completed"
        case .taskSubmittedForApproval: return "Submitted for review"
        case .taskCompletionApproved:   return "Completion approved"
        case .taskCompletionRejected:   return "Completion bounced"
        case .proofAttached:            return "Proof attached"
        case .workSessionLogged:        return "Work session logged"
        case .commentary:               return "Field note"
        case .inspectionCompleted:      return "Inspection done"
        case .presenceConfirmed:        return "Presence confirmed"
        case .streakMilestone:          return "Streak milestone"
        case .dailyTargetHit:           return "Daily target hit"
        case .questCompleted:           return "Quest cleared"
        case .raritySpike:              return "Lucky payout"
        case .receivedThumbsUp:         return "Thumbs up"
        }
    }

    /// Base XP before any multipliers.
    public var baseXP: Int {
        switch self {
        case .firstLogin:               return 25
        case .taskCompletedSelf:        return 12
        case .taskSubmittedForApproval: return 4
        case .taskCompletionApproved:   return 30
        case .taskCompletionRejected:   return 0 // negative handled in engine
        case .proofAttached:            return 5
        case .workSessionLogged:        return 0 // computed from hours in engine
        case .commentary:               return 2
        case .inspectionCompleted:      return 25
        case .presenceConfirmed:        return 8
        case .streakMilestone:          return 0 // computed from milestone size
        case .dailyTargetHit:           return 15
        case .questCompleted:           return 0 // reward provided per-event via XPInputs
        case .raritySpike:              return 0 // computed as multiplier on host event
        case .receivedThumbsUp:         return 1
        }
    }

    public var icon: String {
        switch self {
        case .firstLogin:               return "sparkles"
        case .taskCompletedSelf:        return "checkmark.circle"
        case .taskSubmittedForApproval: return "tray.and.arrow.up"
        case .taskCompletionApproved:   return "seal.fill"
        case .taskCompletionRejected:   return "arrow.uturn.backward.circle"
        case .proofAttached:            return "camera.viewfinder"
        case .workSessionLogged:        return "clock.fill"
        case .commentary:               return "text.bubble"
        case .inspectionCompleted:      return "checkmark.shield.fill"
        case .presenceConfirmed:        return "location.fill"
        case .streakMilestone:          return "flame.fill"
        case .dailyTargetHit:           return "target"
        case .questCompleted:           return "checkmark.seal.fill"
        case .raritySpike:              return "bolt.fill"
        case .receivedThumbsUp:         return "hand.thumbsup.fill"
        }
    }
}

// MARK: - Multipliers (premium-grade math, subtle)

public struct XPMultipliers: Equatable, Sendable {
    public var difficulty: Double = 1.0
    public var approval: Double = 1.0
    public var proof: Double = 1.0
    public var streak: Double = 1.0
    public var rarity: Double = 1.0

    public var combined: Double { difficulty * approval * proof * streak * rarity }

    public static let identity = XPMultipliers()
}

public enum XPDifficulty {
    /// Maps estimated hours → difficulty multiplier. Unknown defaults to 1.0.
    public static func multiplier(estimatedHours: Double?) -> Double {
        guard let h = estimatedHours, h > 0 else { return 1.0 }
        switch h {
        case ..<0.5:  return 1.0
        case ..<4:    return 1.2
        case ..<16:   return 1.5
        default:      return 1.8
        }
    }
}

public enum XPApproval {
    /// Solo work (creator closes own task). Slightly under-weighted to discourage gaming.
    public static let selfOnly: Double = 0.6
    /// Standard verified work. Default weight.
    public static let standard: Double = 1.0
    /// Closed by assignee + confirmed by creator. Highest trust.
    public static let creatorVerified: Double = 1.5
}

public enum XPProof {
    /// Multipliers stack on the *host* completion event when proof exists.
    public static func multiplier(hasPhoto: Bool, hasComment: Bool) -> Double {
        if hasPhoto && hasComment { return 1.5 }
        if hasPhoto { return 1.25 }
        if hasComment { return 1.1 }
        return 1.0
    }
}

public enum XPStreak {
    /// Streak multiplier table. Caps at 1.4 (100+ day cohort).
    public static func multiplier(days: Int) -> Double {
        switch days {
        case ..<1:    return 1.0
        case 1...2:   return 1.0
        case 3...6:   return 1.05
        case 7...13:  return 1.10
        case 14...29: return 1.15
        case 30...59: return 1.25
        case 60...99: return 1.30
        default:      return 1.40
        }
    }

    /// Milestones that trigger a one-shot bonus (`streakMilestone` event) when reached.
    public static let milestones: [Int] = [3, 7, 14, 30, 60, 100, 200, 365]

    public static func bonusXP(forMilestone days: Int) -> Int {
        switch days {
        case 3:   return 15
        case 7:   return 40
        case 14:  return 80
        case 30:  return 200
        case 60:  return 400
        case 100: return 1000
        case 200: return 2500
        case 365: return 10_000
        default:  return max(15, days * 5)
        }
    }
}

public enum XPRarity {
    /// Probability of a rarity spike on a qualifying event.
    public static let probability: Double = 0.05
    /// Multiplier applied when spike fires.
    public static let multiplier: Double = 2.0

    /// Deterministic per-event roll: same `eventSignature` → same outcome forever (idempotent).
    public static func rolls(eventSignature: String) -> Bool {
        var hasher = Hasher()
        hasher.combine("xp.rarity.v1")
        hasher.combine(eventSignature)
        let h = UInt64(bitPattern: Int64(hasher.finalize()))
        let bucket = Double(h % 10_000) / 10_000.0
        return bucket < probability
    }
}

// MARK: - XP record (the unit of award)

public struct XPRecord: Identifiable, Equatable, Sendable {
    public let id: UUID
    /// Stable per-source signature: `(kind, sourceKey, userKey)`. Idempotency key.
    public let signature: String
    public let userKey: String
    public let kind: XPEventKind
    public let baseXP: Int
    public let multipliers: XPMultipliers
    public let totalXP: Int
    public let occurredAt: Date
    public let title: String
    public let detail: String?

    public init(
        id: UUID = UUID(),
        signature: String,
        userKey: String,
        kind: XPEventKind,
        baseXP: Int,
        multipliers: XPMultipliers,
        totalXP: Int,
        occurredAt: Date = Date(),
        title: String,
        detail: String? = nil
    ) {
        self.id = id
        self.signature = signature
        self.userKey = userKey
        self.kind = kind
        self.baseXP = baseXP
        self.multipliers = multipliers
        self.totalXP = totalXP
        self.occurredAt = occurredAt
        self.title = title
        self.detail = detail
    }
}

// MARK: - Engine (deterministic, idempotent)

public struct XPInputs: Sendable {
    public var kind: XPEventKind
    public var userKey: String
    /// Domain-specific stable id (e.g. `task.completion.<taskId>` or `event.<evtId>`).
    public var sourceKey: String
    public var occurredAt: Date
    public var detail: String?

    // Optional context — drives multipliers + computed bases.
    public var estimatedHours: Double?
    public var approvalKind: XPApprovalKind
    public var hasPhoto: Bool
    public var hasComment: Bool
    public var streakDays: Int
    public var hours: Double?     // only for workSessionLogged
    public var milestoneDays: Int? // only for streakMilestone
    public var questRewardXP: Int? // only for questCompleted

    public init(
        kind: XPEventKind,
        userKey: String,
        sourceKey: String,
        occurredAt: Date = Date(),
        detail: String? = nil,
        estimatedHours: Double? = nil,
        approvalKind: XPApprovalKind = .standard,
        hasPhoto: Bool = false,
        hasComment: Bool = false,
        streakDays: Int = 0,
        hours: Double? = nil,
        milestoneDays: Int? = nil,
        questRewardXP: Int? = nil
    ) {
        self.kind = kind
        self.userKey = userKey
        self.sourceKey = sourceKey
        self.occurredAt = occurredAt
        self.detail = detail
        self.estimatedHours = estimatedHours
        self.approvalKind = approvalKind
        self.hasPhoto = hasPhoto
        self.hasComment = hasComment
        self.streakDays = streakDays
        self.hours = hours
        self.milestoneDays = milestoneDays
        self.questRewardXP = questRewardXP
    }
}

public enum XPApprovalKind: Sendable {
    case selfOnly
    case standard
    case creatorVerified
    case rejection

    public var multiplier: Double {
        switch self {
        case .selfOnly:        return XPApproval.selfOnly
        case .standard:        return XPApproval.standard
        case .creatorVerified: return XPApproval.creatorVerified
        case .rejection:       return 0.0
        }
    }
}

public enum XPEngine {
    /// Pure computation — no side effects. Returns `nil` for kinds that yield zero.
    public static func compute(_ input: XPInputs) -> XPRecord? {
        let signature = "\(input.kind.rawValue)|\(input.userKey)|\(input.sourceKey)"

        // Resolve base XP per kind.
        var baseXP: Int
        var multipliers = XPMultipliers.identity

        switch input.kind {
        case .taskCompletedSelf, .taskCompletionApproved:
            baseXP = input.kind.baseXP
            multipliers.difficulty = XPDifficulty.multiplier(estimatedHours: input.estimatedHours)
            multipliers.approval = input.approvalKind.multiplier
            multipliers.proof = XPProof.multiplier(hasPhoto: input.hasPhoto, hasComment: input.hasComment)
            multipliers.streak = XPStreak.multiplier(days: input.streakDays)

        case .proofAttached, .commentary, .inspectionCompleted, .presenceConfirmed, .taskSubmittedForApproval:
            baseXP = input.kind.baseXP
            multipliers.streak = XPStreak.multiplier(days: input.streakDays)

        case .workSessionLogged:
            // 10 XP per hour, capped at 8h per submission.
            let h = max(0, min(input.hours ?? 0, 8))
            baseXP = Int((h * 10).rounded())
            multipliers.streak = XPStreak.multiplier(days: input.streakDays)

        case .streakMilestone:
            let days = max(1, input.milestoneDays ?? 0)
            baseXP = XPStreak.bonusXP(forMilestone: days)

        case .dailyTargetHit:
            baseXP = input.kind.baseXP
            multipliers.streak = XPStreak.multiplier(days: input.streakDays)

        case .questCompleted:
            // Quest reward is supplied verbatim from the catalog. No multipliers —
            // quest XP is already balanced relative to the host actions.
            baseXP = max(0, input.questRewardXP ?? 0)

        case .firstLogin, .receivedThumbsUp:
            baseXP = input.kind.baseXP

        case .raritySpike:
            // The host event already paid. Spike adds (rarityMultiplier - 1) × that base.
            baseXP = 0

        case .taskCompletionRejected:
            // Penalty: small bite back. Stays small to avoid demoralization.
            baseXP = -10
        }

        // Rarity roll (only on completion-class events).
        if Self.qualifiesForRarity(kind: input.kind),
           XPRarity.rolls(eventSignature: signature) {
            multipliers.rarity = XPRarity.multiplier
        }

        let totalRaw = Double(baseXP) * multipliers.combined
        let total = baseXP < 0 ? Int(totalRaw.rounded(.down)) : Int(totalRaw.rounded())
        if total == 0 && baseXP == 0 { return nil }

        return XPRecord(
            signature: signature,
            userKey: input.userKey,
            kind: input.kind,
            baseXP: baseXP,
            multipliers: multipliers,
            totalXP: total,
            occurredAt: input.occurredAt,
            title: input.kind.title,
            detail: input.detail
        )
    }

    public static func qualifiesForRarity(kind: XPEventKind) -> Bool {
        switch kind {
        case .taskCompletedSelf,
             .taskCompletionApproved,
             .inspectionCompleted,
             .workSessionLogged:
            return true
        default:
            return false
        }
    }
}

// MARK: - Snapshot (cheap value the UI consumes)

public struct GamificationSnapshot: Equatable, Sendable {
    public let totalXP: Int
    public let level: Int
    public let levelFloorXP: Int
    public let levelCeilingXP: Int
    public let progressIntoLevel: Double
    public let xpToNextLevel: Int
    public let rank: Rank
    public let streakDays: Int
    public let bestStreakDays: Int
    public let reliability: Int // 0..100
    public let dailyTargetHits: Int // entries today that count toward daily target
    public let dailyTarget: Int
    public let lastActionAt: Date?

    public init(
        totalXP: Int,
        streakDays: Int,
        bestStreakDays: Int,
        reliability: Int,
        dailyTargetHits: Int,
        dailyTarget: Int,
        lastActionAt: Date?
    ) {
        self.totalXP = totalXP
        self.level = XPCurve.level(forXP: totalXP)
        self.levelFloorXP = XPCurve.xpToReach(level: self.level)
        self.levelCeilingXP = XPCurve.xpToReach(level: self.level + 1)
        self.progressIntoLevel = XPCurve.progressIntoLevel(forXP: totalXP)
        self.xpToNextLevel = XPCurve.xpRemaining(toNextLevelFor: totalXP)
        self.rank = Rank.forLevel(self.level)
        self.streakDays = streakDays
        self.bestStreakDays = bestStreakDays
        self.reliability = reliability
        self.dailyTargetHits = dailyTargetHits
        self.dailyTarget = dailyTarget
        self.lastActionAt = lastActionAt
    }

    public static let empty = GamificationSnapshot(
        totalXP: 0,
        streakDays: 0,
        bestStreakDays: 0,
        reliability: 0,
        dailyTargetHits: 0,
        dailyTarget: 3,
        lastActionAt: nil
    )
}
