import SwiftUI

/// Compact "what to chase next" card for the My Score deck.
///
/// Replaces the old `ReliabilityCard` (corporate trust score = drives people away).
/// Shows up to 3 in-progress quests with progress rings — instant, glanceable, addictive.
struct ActiveQuestsCard: View {
    @ObservedObject private var manager = GamificationManager.shared
    @State private var progresses: [QuestProgress] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(rankHex: Rank.operator_.toneHex))
                Text("Active quests")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(rightLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if visibleQuests.isEmpty {
                emptyState
            } else {
                VStack(spacing: 8) {
                    ForEach(visibleQuests) { p in
                        QuestMiniRow(progress: p)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .onAppear { refresh() }
        .onChange(of: manager.lastEvent) { _, _ in refresh() }
        .onChange(of: manager.snapshot) { _, _ in refresh() }
    }

    private func refresh() {
        progresses = manager.questProgress()
    }

    private var visibleQuests: [QuestProgress] {
        // Prefer daily, then weekly, then mastery — skip claimed.
        let order: [QuestCadence] = [.daily, .weekly, .lifetime]
        var picked: [QuestProgress] = []
        for cadence in order {
            let pool = progresses
                .filter { $0.quest.cadence == cadence && !$0.claimed }
                .sorted { lhs, rhs in
                    if lhs.isComplete != rhs.isComplete { return lhs.isComplete && !rhs.isComplete }
                    return lhs.fraction > rhs.fraction
                }
            for p in pool where picked.count < 3 { picked.append(p) }
            if picked.count >= 3 { break }
        }
        return picked
    }

    private var rightLabel: String {
        let cleared = progresses.filter { $0.claimed }.count
        let total = progresses.count
        guard total > 0 else { return "" }
        return "\(cleared)/\(total) cleared"
    }

    private var emptyState: some View {
        Text("All quests cleared. New ones unlock tomorrow.")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.vertical, 6)
    }
}

private struct QuestMiniRow: View {
    let progress: QuestProgress

    @Environment(\.dismiss) private var dismiss

    private var tint: Color {
        if progress.isComplete { return Color(rankHex: Rank.specialist.toneHex) }
        return Color(rankHex: Rank.operator_.toneHex)
    }

    private var showsActionButton: Bool {
        progress.quest.action.hasAction && !progress.isComplete
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: progress.quest.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(Circle().fill(tint.opacity(0.13)))

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(progress.quest.title)
                        .font(.system(size: 12, weight: .semibold))
                    Text("·  +\(progress.quest.rewardXP)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer(minLength: 8)
                    Text("\(progress.displayCurrent)/\(progress.displayTarget)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    bar
                        .frame(height: 4)
                    if showsActionButton {
                        actionButton
                    }
                }
            }
        }
    }

    private var actionButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            QuestActionRouter.shared.request(progress.quest.action)
            dismiss()
        } label: {
            HStack(spacing: 3) {
                Image(systemName: progress.quest.action.icon)
                    .font(.system(size: 9, weight: .bold))
                Text("Go")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(tint)
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    private var bar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.07))
                Capsule()
                    .fill(tint.opacity(0.85))
                    .frame(width: proxy.size.width * CGFloat(progress.fraction))
            }
        }
    }
}

#Preview {
    ActiveQuestsCard()
        .padding()
        .background(Color(.systemGroupedBackground))
}
