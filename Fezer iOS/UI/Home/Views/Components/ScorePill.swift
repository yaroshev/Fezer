import SwiftUI

/// **Entry button (top-trailing):** geometry is locked to a 40pt disk so the home chrome is unchanged.
/// Inside the disk: rank-toned thin progress ring + current level glyph.
/// A small streak flame appears only at 3+ day streaks (no clutter for new users).
struct ScorePill: View {
    let totalPoints: Int
    var snapshot: GamificationSnapshot?
    var onTap: () -> Void

    private let circleDiameter: CGFloat = 40

    init(totalPoints: Int, snapshot: GamificationSnapshot? = nil, onTap: @escaping () -> Void) {
        self.totalPoints = totalPoints
        self.snapshot = snapshot
        self.onTap = onTap
    }

    private var resolved: GamificationSnapshot {
        if let s = snapshot { return s }
        return GamificationSnapshot(
            totalXP: totalPoints,
            streakDays: 0,
            bestStreakDays: 0,
            reliability: 0,
            dailyTargetHits: 0,
            dailyTarget: 3,
            lastActionAt: nil
        )
    }

    var body: some View {
        Button(action: onTap) {
            ScorePillCore(snapshot: resolved, diameter: circleDiameter)
                .homeTopChromeLiquidDisk(diameter: circleDiameter)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel(Text("Level \(resolved.level), \(resolved.rank.title), \(resolved.totalXP) XP"))
    }
}

private struct ScorePillCore: View {
    let snapshot: GamificationSnapshot
    let diameter: CGFloat

    private var ringColor: Color { Color(hex: snapshot.rank.toneHex) }
    private var levelText: String {
        // Cap rendered digits to keep glyph readable inside the 40pt disk.
        snapshot.level <= 99 ? "\(snapshot.level)" : "★"
    }

    var body: some View {
        ZStack {
            // Background ring (track).
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 2)
                .padding(2.5)

            // Progress ring.
            Circle()
                .trim(from: 0, to: max(0.02, CGFloat(snapshot.progressIntoLevel)))
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(2.5)
                .animation(.easeInOut(duration: 0.6), value: snapshot.progressIntoLevel)

            Text(levelText)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)

            // Streak accent (top-right of the disk) — fade in only when meaningful.
            if snapshot.streakDays >= 3 {
                Image(systemName: "flame.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.orange)
                    .padding(2)
                    .background(Circle().fill(.background))
                    .offset(x: diameter * 0.30, y: -diameter * 0.30)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: diameter, height: diameter)
        .animation(.easeInOut(duration: 0.25), value: snapshot.streakDays)
    }
}

