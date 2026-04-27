import SwiftUI

/// **My Score** — the user's progression deck. Reads `GamificationManager` so the level ring,
/// streak, reliability bar, and activity feed all live-update as XP lands.
struct MyScoreView: View {
    @StateObject private var viewModel: ScoreViewModel

    init(userKey: String, ledger: PointsLedgerService) {
        _viewModel = StateObject(wrappedValue: ScoreViewModel(userKey: userKey, ledger: ledger))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                ProgressionHeader(snapshot: viewModel.snapshot)
                StatsStrip(snapshot: viewModel.snapshot)
                ActiveQuestsCard()
                ActivityFeed(entries: viewModel.recentEntries)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("My Score")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.refresh() }
    }
}

// MARK: - Header

private struct ProgressionHeader: View {
    let snapshot: GamificationSnapshot

    var body: some View {
        VStack(spacing: 14) {
            LevelProgressRing(
                level: snapshot.level,
                progress: snapshot.progressIntoLevel,
                rank: snapshot.rank,
                diameter: 110,
                lineWidth: 7
            )
            VStack(spacing: 4) {
                RankBadge(rank: snapshot.rank, level: snapshot.level, size: .large)
                HStack(spacing: 8) {
                    Text("\(snapshot.totalXP) XP")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("·").foregroundStyle(.secondary)
                    Text("\(snapshot.xpToNextLevel) to Lv \(snapshot.level + 1)")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Stats strip (streak / best / since-launch)

private struct StatsStrip: View {
    let snapshot: GamificationSnapshot

    var body: some View {
        HStack(spacing: 10) {
            stat(value: "\(snapshot.streakDays)", label: "Day streak", icon: "flame.fill", tint: .orange)
            stat(value: "\(snapshot.bestStreakDays)", label: "Best streak", icon: "trophy.fill", tint: .yellow)
            stat(value: "\(snapshot.dailyTargetHits)/\(snapshot.dailyTarget)", label: "Today", icon: "target", tint: .blue)
        }
    }

    private func stat(value: String, label: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Activity feed

private struct ActivityFeed: View {
    let entries: [PointsLedgerEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent activity")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            if entries.isEmpty {
                Text("Complete a task to earn your first XP.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
                    .padding(.horizontal, 14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                        ActivityRow(entry: entry)
                        if idx < entries.count - 1 {
                            Divider().padding(.leading, 44)
                        }
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}

private struct ActivityRow: View {
    let entry: PointsLedgerEntry

    private var amountTone: Color {
        if entry.pointsAwarded > 0 { return .green }
        if entry.pointsAwarded < 0 { return .red }
        return .secondary
    }

    private var hasMultiplier: Bool {
        let m = entry.multipliers.combined
        return m > 1.04 || m < 0.96
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: entry.event.kind.icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(0.06)))

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 13, weight: .semibold))
                HStack(spacing: 6) {
                    if let d = entry.details, !d.isEmpty {
                        Text(d).font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if hasMultiplier {
                        Text(String(format: "·  ×%.2f", entry.multipliers.combined))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Text("·  \(Self.relative.localizedString(for: entry.event.occurredAt, relativeTo: Date()))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 6)

            Text(entry.pointsAwarded > 0 ? "+\(entry.pointsAwarded)" : "\(entry.pointsAwarded)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(amountTone)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()
}

#Preview {
    NavigationStack {
        MyScoreView(userKey: "preview", ledger: PointsLedgerService())
    }
}
