import SwiftUI

/// Quests tab — replaces the old static Rules catalog.
///
/// Three sections (Daily / Weekly / Mastery), live progress bars, auto-claim. The user
/// never has to tap "Claim" — the engine pays out the moment a target is met and a toast
/// pops. Completed-and-claimed quests stay visible (greyed) to reinforce streak feedback.
struct QuestsView: View {
    @ObservedObject private var manager = GamificationManager.shared
    @State private var progresses: [QuestProgress] = []

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                section(title: "Today", subtitle: "Resets at midnight", items: items(for: .daily))
                section(title: "This week", subtitle: "Resets Monday", items: items(for: .weekly))
                section(title: "Mastery", subtitle: "Lifetime achievements", items: items(for: .lifetime))
                explainerCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Quests")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refresh() }
        .onChange(of: manager.lastEvent) { _, _ in refresh() }
        .onChange(of: manager.snapshot) { _, _ in refresh() }
    }

    private func refresh() {
        progresses = manager.questProgress()
    }

    private func items(for cadence: QuestCadence) -> [QuestProgress] {
        progresses
            .filter { $0.quest.cadence == cadence }
            .sorted { lhs, rhs in
                // Incomplete first, then by completion %, then by reward.
                if lhs.claimed != rhs.claimed { return !lhs.claimed && rhs.claimed }
                if lhs.isComplete != rhs.isComplete { return !lhs.isComplete && rhs.isComplete }
                if lhs.fraction != rhs.fraction { return lhs.fraction > rhs.fraction }
                return lhs.quest.rewardXP > rhs.quest.rewardXP
            }
    }

    @ViewBuilder
    private func section(title: String, subtitle: String, items: [QuestProgress]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold))
                    Spacer()
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, p in
                        QuestRow(progress: p)
                        if idx < items.count - 1 {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
        }
    }

    private var explainerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("How it works")
                .font(.system(size: 13, weight: .semibold))
            Text("Tap **Go** on any quest to jump straight into the work that earns it. Rewards pay out the moment you hit the target — no claim button, no friction. XP comes from real work, capped to keep it honest.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Row

private struct QuestRow: View {
    let progress: QuestProgress

    @Environment(\.dismiss) private var dismiss

    private var tint: Color {
        if progress.claimed { return .green }
        if progress.isComplete { return Color(rankHex: Rank.specialist.toneHex) }
        return Color(rankHex: Rank.operator_.toneHex)
    }

    private var statusLabel: String {
        if progress.claimed { return "Claimed" }
        if progress.isComplete { return "Ready" }
        return "\(progress.displayCurrent) / \(progress.displayTarget)"
    }

    /// Show the GO button only when there's something the user can actively do AND
    /// the quest isn't already finished/claimed for the current period.
    private var showsActionButton: Bool {
        progress.quest.action.hasAction && !progress.claimed && !progress.isComplete
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.15))
                Image(systemName: progress.quest.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(progress.quest.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(progress.claimed ? .secondary : .primary)
                    Spacer(minLength: 8)
                    rewardChip
                }
                Text(progress.quest.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                progressBar
                    .frame(height: 5)

                HStack(spacing: 8) {
                    Text(statusLabel)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(progress.claimed ? .green : .secondary)
                    if progress.claimed, let claimedAt = progress.claimedAt {
                        Text("·  \(Self.relative.localizedString(for: claimedAt, relativeTo: Date()))")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if showsActionButton {
                        actionButton
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .opacity(progress.claimed ? 0.85 : 1)
    }

    private var actionButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            QuestActionRouter.shared.request(progress.quest.action)
            dismiss()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: progress.quest.action.icon)
                    .font(.system(size: 10, weight: .bold))
                Text(progress.quest.action.label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(tint)
                    .shadow(color: tint.opacity(0.35), radius: 4, x: 0, y: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var rewardChip: some View {
        HStack(spacing: 3) {
            if progress.claimed {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .bold))
            }
            Text("+\(progress.quest.rewardXP)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(progress.claimed ? .green : tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill((progress.claimed ? Color.green : tint).opacity(0.13))
        )
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.07))
                Capsule()
                    .fill(tint.opacity(progress.claimed ? 0.7 : 0.85))
                    .frame(width: proxy.size.width * CGFloat(progress.fraction))
            }
        }
    }

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()
}

#Preview {
    NavigationStack {
        QuestsView()
    }
}
