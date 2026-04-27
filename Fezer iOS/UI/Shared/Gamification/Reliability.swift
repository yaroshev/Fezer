import Foundation

/// Reliability is the user-facing "trust score": did your work get approved? Did you log proof?
/// Did you keep showing up? It is *derived* from the ledger over the last 30 days.
public struct ReliabilityInputs: Equatable, Sendable {
    public var approvedCount: Int
    public var rejectedCount: Int
    public var completionsTotal: Int
    public var proofCount: Int
    public var inspectionsCount: Int
    public var streakDays: Int

    public init(
        approvedCount: Int = 0,
        rejectedCount: Int = 0,
        completionsTotal: Int = 0,
        proofCount: Int = 0,
        inspectionsCount: Int = 0,
        streakDays: Int = 0
    ) {
        self.approvedCount = approvedCount
        self.rejectedCount = rejectedCount
        self.completionsTotal = completionsTotal
        self.proofCount = proofCount
        self.inspectionsCount = inspectionsCount
        self.streakDays = streakDays
    }
}

public enum ReliabilityService {
    /// Returns 0..100. Weighted blend:
    /// - Approval pass-through (40%)
    /// - Proof attach rate    (25%)
    /// - Inspection cadence   (15%)
    /// - Streak commitment    (20%)
    public static func score(_ inputs: ReliabilityInputs) -> Int {
        let approvalRate: Double = {
            let total = inputs.approvedCount + inputs.rejectedCount
            guard total > 0 else { return 0.7 } // neutral floor when there's no signal yet
            return Double(inputs.approvedCount) / Double(total)
        }()

        let proofRate: Double = {
            guard inputs.completionsTotal > 0 else { return 0.5 }
            return min(1.0, Double(inputs.proofCount) / Double(inputs.completionsTotal))
        }()

        let inspectionWeight: Double = {
            // Saturates at 4 inspections / 30d.
            return min(1.0, Double(inputs.inspectionsCount) / 4.0)
        }()

        let streakWeight: Double = {
            // Saturates at 14 days. Beyond that streak is recognized in the streak number itself.
            return min(1.0, Double(inputs.streakDays) / 14.0)
        }()

        let blended =
            approvalRate * 0.40 +
            proofRate    * 0.25 +
            inspectionWeight * 0.15 +
            streakWeight * 0.20

        return max(0, min(100, Int((blended * 100).rounded())))
    }
}
