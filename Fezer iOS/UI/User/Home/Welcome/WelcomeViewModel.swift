import SwiftUI

@MainActor
final class WelcomeViewModel: ObservableObject {
    enum Phase {
        case hidden
        case welcomeCard
        case tour
    }

    struct Step: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let highlightRect: CGRect?
    }

    @Published var phase: Phase = .hidden
    @Published var steps: [Step] = []
    @Published var currentStepIndex: Int = 0

    // Anchors captured from views to drive highlights
    @Published var topBarRect: CGRect? = nil

    private let userDefaults = UserDefaults.standard
    private let userId: UUID
    private var hasConfiguredInitialSteps = false

    init(userId: UUID) {
        self.userId = userId
    }

    private var seenKey: String { "welcome_seen_v2_\(userId.uuidString)" }

    func evaluateShowWelcome() {
        if !userDefaults.bool(forKey: seenKey) {
            phase = .welcomeCard
        } else {
            phase = .hidden
        }
    }

    func dismissWelcomeCard(markSeen: Bool = true) {
        if markSeen { userDefaults.set(true, forKey: seenKey) }
        phase = .hidden
    }

    func startTour(force: Bool = false) {
        if !force { userDefaults.set(true, forKey: seenKey) }
        configureStepsIfNeeded()
        currentStepIndex = 0
        phase = .tour
    }

    func nextStep() {
        guard currentStepIndex + 1 < steps.count else {
            endTour()
            return
        }
        currentStepIndex += 1
    }

    func skipTour() {
        endTour()
    }

    private func endTour() {
        phase = .hidden
    }

    func updateAnchor(_ anchor: WelcomeAnchor, rect: CGRect) {
        switch anchor {
        case .topBar:
            if topBarRect != rect { topBarRect = rect; hasConfiguredInitialSteps = false }
        }
    }

    private func configureStepsIfNeeded() {
        guard !hasConfiguredInitialSteps else { return }

        let step0 = Step(
            title: "Welcome to Fezer",
            message: "This is your home. Switch boards and manage your work here.",
            highlightRect: nil
        )

        let step1 = Step(
            title: "Quick Actions",
            message: "Use the top bar to check score, create, customize, and open settings.",
            highlightRect: topBarRect
        )

        steps = [step0, step1]
        hasConfiguredInitialSteps = true
    }
}

enum WelcomeAnchor: Hashable {
    case topBar
}


