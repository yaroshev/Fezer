import SwiftUI

/// Standalone level + progress ring. Larger sibling of `ScorePill`. Used in
/// score sheets and profile, never in the home top chrome (which is locked).
struct LevelProgressRing: View {
    let level: Int
    let progress: Double
    var rank: Rank
    var diameter: CGFloat = 80
    var lineWidth: CGFloat = 5

    private var tone: Color { Color(rankHex: rank.toneHex) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0.02, CGFloat(progress)))
                .stroke(tone, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.6), value: progress)

            VStack(spacing: 0) {
                Text("\(level)")
                    .font(.system(size: diameter * 0.42, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Text("LV")
                    .font(.system(size: diameter * 0.13, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(.secondary)
                    .offset(y: -diameter * 0.04)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityLabel(Text("Level \(level), \(rank.title)"))
    }
}

#Preview {
    LevelProgressRing(level: 12, progress: 0.42, rank: .operator_)
        .padding()
}
