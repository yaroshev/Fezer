import SwiftUI

/// Transient XP toast that floats just under the home top chrome.
///
/// Subscribes to `GamificationManager.lastEvent` + `pendingLevelUp` and renders
/// a tiny pill the user can ignore. Auto-dismisses; never blocks input.
///
/// Mount once at the app root or HomeView root via:
///   `.overlay(alignment: .top) { XPToastOverlay() }`
struct XPToastOverlay: View {
    @ObservedObject private var manager = GamificationManager.shared
    @State private var queue: [ToastItem] = []
    @State private var visible: ToastItem?

    fileprivate struct ToastItem: Identifiable, Equatable {
        let id = UUID()
        let icon: String
        let title: String
        let detail: String?
        let amount: Int
        let tone: Color
        let isLevelUp: Bool
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            if let item = visible {
                XPToastPill(item: item)
                    .padding(.top, 96) // sits below the top-trailing chrome (40pt disk + breathing room)
                    .padding(.horizontal, 20)
                    .transition(.asymmetric(
                        insertion: .move(edge: .top).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
        .allowsHitTesting(false)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: visible)
        .onChange(of: manager.lastEvent) { _, new in
            guard let entry = new else { return }
            enqueue(.fromLedger(entry))
        }
        .onChange(of: manager.pendingLevelUp) { _, new in
            guard let evt = new else { return }
            enqueue(.fromLevelUp(evt))
            // Consume so it doesn't fire on re-mount.
            manager.pendingLevelUp = nil
        }
    }

    private func enqueue(_ item: ToastItem) {
        // Keep level-ups front and center; drop tail of low-value items if queue piles up.
        if queue.count > 4 { queue.removeFirst(queue.count - 4) }
        queue.append(item)
        showNextIfIdle()
    }

    private func showNextIfIdle() {
        guard visible == nil, let next = queue.first else { return }
        queue.removeFirst()
        visible = next
        let dwell: TimeInterval = next.isLevelUp ? 2.8 : 1.6
        DispatchQueue.main.asyncAfter(deadline: .now() + dwell) {
            visible = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                showNextIfIdle()
            }
        }
    }
}

private extension XPToastOverlay.ToastItem {
    static func fromLedger(_ entry: PointsLedgerEntry) -> Self {
        let kind = entry.event.kind
        return .init(
            icon: kind.icon,
            title: kind.title,
            detail: entry.details,
            amount: entry.pointsAwarded,
            tone: tone(for: kind),
            isLevelUp: false
        )
    }
    static func fromLevelUp(_ evt: LevelUpEvent) -> Self {
        .init(
            icon: "arrow.up.circle.fill",
            title: "Level up",
            detail: "\(evt.rank.title) · Lv \(evt.toLevel)",
            amount: 0,
            tone: Color(rankHex: evt.rank.toneHex),
            isLevelUp: true
        )
    }

    static func tone(for kind: XPEventKind) -> Color {
        switch kind {
        case .taskCompletionApproved, .inspectionCompleted: return Color(rankHex: Rank.specialist.toneHex)
        case .streakMilestone, .dailyTargetHit:             return .orange
        case .questCompleted:                               return Color(rankHex: Rank.captain.toneHex)
        case .raritySpike:                                  return Color(rankHex: Rank.legend.toneHex)
        case .taskCompletionRejected:                       return .red
        default:                                            return Color(rankHex: Rank.operator_.toneHex)
        }
    }
}

private struct XPToastPill: View {
    let item: XPToastOverlay.ToastItem

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(item.isLevelUp ? Color.white : item.tone)
                .frame(width: 22, height: 22)
                .background(
                    Circle().fill(item.isLevelUp ? item.tone : item.tone.opacity(0.15))
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                if let d = item.detail, !d.isEmpty {
                    Text(d)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if item.amount != 0 {
                Text(item.amount > 0 ? "+\(item.amount)" : "\(item.amount)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(item.amount > 0 ? Color.green : Color.red)
            } else if item.isLevelUp {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(item.tone)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: 320)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
    }
}
