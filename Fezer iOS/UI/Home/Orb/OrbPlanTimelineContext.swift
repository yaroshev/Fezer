import Foundation
import SwiftUI

/// Shared spine state between `TimeDilatorView` and the expanded Plan panel (picker + create flow).
final class OrbPlanTimelineContext: ObservableObject {
    @Published var scrollOffset: TimeInterval = 0
    @Published var focusedSlotStart: Date?
    @Published var focusedSlotHasTasks: Bool = false
    @Published var zoom: CGFloat = 0.35
    /// When set, the spine center is locked to this instant so it does not drift as `Date()` advances (picker + spine stay aligned).
    @Published var pinnedCenterDate: Date?

    func contentScrollOffset(at referenceNow: Date) -> TimeInterval {
        if let pin = pinnedCenterDate {
            return pin.timeIntervalSince(referenceNow)
        }
        return scrollOffset
    }
}
