import SwiftUI

/// Inline badge used in places that aren't the locked top-trailing entry button —
/// e.g. profile rows, inline tappable rank surfaces. Shows **Rank · Lv N · XP**
/// with a thin tone bar reflecting progress to next level.
struct GamificationBadgeView: View {
    @ObservedObject private var manager = GamificationManager.shared
    let onTap: () -> Void

    private var snap: GamificationSnapshot { manager.snapshot }
    private var rankColor: Color { Color(rankHex: snap.rank.toneHex) }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    RankDot(color: rankColor)
                    Text(snap.rank.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("· Lv \(snap.level)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text("\(snap.totalXP) XP")
                        .font(.system(size: 13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }
                ProgressBar(progress: snap.progressIntoLevel, color: rankColor)
                    .frame(height: 3)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(snap.rank.title), Level \(snap.level), \(snap.totalXP) XP"))
    }
}

private struct RankDot: View {
    let color: Color
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: 0.5))
    }
}

private struct ProgressBar: View {
    let progress: Double
    let color: Color
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(color.opacity(0.85))
                    .frame(width: max(2, proxy.size.width * CGFloat(min(max(progress, 0), 1))))
            }
        }
    }
}

extension Color {
    /// Convenience alias used across gamification views — all `Rank.toneHex` is RRGGBB.
    init(rankHex hex: String) {
        self = Color(hex: hex)
    }
}

#Preview {
    GamificationBadgeView(onTap: {})
        .padding()
}
