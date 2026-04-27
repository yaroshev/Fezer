import SwiftUI

/// Bundle drill-down for **optional secondary** inventory on the What step only. Footer **Back** pops this before leaving the step.
@MainActor
final class PlanWhatSecondaryNavHolder: ObservableObject {
    enum Nav: Equatable {
        case root
        case bundleContents(orgId: UUID, bundle: Obj)
    }

    @Published var nav: Nav = .root

    @discardableResult
    func tryPopFooterBack() -> Bool {
        switch nav {
        case .root:
            return false
        case .bundleContents:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            nav = .root
            return true
        }
    }

    func reset() {
        nav = .root
    }
}
