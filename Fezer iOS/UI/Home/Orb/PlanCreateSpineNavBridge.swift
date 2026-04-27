import SwiftUI

/// Bridges **Back** / **Next** (or **Create**) from `OrbExpandedPlanEmptySlotView` into `TimeDilatorView` for the bottom strip during plan creation (no scrubbable spine — scheduling is in the sheet).
@MainActor
final class PlanCreateSpineNavBridge: ObservableObject {
    @Published var isActive: Bool = false
    @Published var showBackButton: Bool = false
    @Published var canAdvance: Bool = false
    @Published var isReviewStep: Bool = false

    var onBack: () -> Void = {}
    var onPrimary: () -> Void = {}

    func back() {
        onBack()
    }

    func primary() {
        onPrimary()
    }

    func configure(
        showBack: Bool,
        canAdvance: Bool,
        isReview: Bool,
        back: @escaping () -> Void,
        primary: @escaping () -> Void
    ) {
        showBackButton = showBack
        self.canAdvance = canAdvance
        isReviewStep = isReview
        onBack = back
        onPrimary = primary
        isActive = true
    }

    func deactivate() {
        isActive = false
    }
}
