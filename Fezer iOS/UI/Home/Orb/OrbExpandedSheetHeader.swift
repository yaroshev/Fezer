import SwiftUI

/// Center shows the active mode as a single word.
/// **Plan:** leading opens the scanner. **Chat:** leading returns to Plan.
/// When `planCreateFlowActive` is true, the leading control becomes **close** (same slot) and exits plan creation.
struct OrbExpandedSheetHeader: View {
    @Binding var segment: OrbExpandedSegment
    /// Plan empty-slot **Create** flow: replace chat/plan switcher with dismiss.
    var planCreateFlowActive: Bool = false
    var onExitPlanCreate: (() -> Void)? = nil

    @EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator

    private let circleSide: CGFloat = 44

    var body: some View {
        HStack(spacing: 0) {
            leadingCircleButton

            Spacer(minLength: 0)

            Text(segment.title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.primary)
                .contentTransition(.interpolate)
                .animation(.easeInOut(duration: 0.22), value: segment)
                .accessibilityLabel(segment.title)

            Spacer(minLength: 0)

            Color.clear
                .frame(width: circleSide, height: circleSide)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var leadingCircleButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if planCreateFlowActive {
                withAnimation(.easeInOut(duration: 0.22)) {
                    onExitPlanCreate?()
                }
            } else if segment == .plan {
                scanCoordinator.presentScanner(withCode: "")
            } else {
                withAnimation(.easeInOut(duration: 0.22)) {
                    segment = .plan
                }
            }
        } label: {
            Image(systemName: planCreateFlowActive ? "xmark" : (segment == .plan ? "barcode.viewfinder" : segment.peerSystemImage))
                .font(.system(size: planCreateFlowActive ? 17 : 18, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: circleSide, height: circleSide)
                .background(
                    Circle()
                        .fill(Color.blue)
                )
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLeadingLabel)
    }

    private var accessibilityLeadingLabel: String {
        if planCreateFlowActive {
            return "Cancel plan creation"
        }
        if segment == .plan {
            return "Open scanner"
        }
        return "Show plan"
    }
}
