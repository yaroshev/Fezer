import SwiftUI

/// Period-scoped leaderboard. Top 3 get a tonal medal; the active user is pinned visually.
struct LeaderboardListView: View {
    @StateObject private var viewModel: LeaderboardViewModel
    private let activeUserKey: String?

    init(
        leaderboardService: LeaderboardService,
        displayNameProvider: @escaping (String) -> String,
        activeUserKey: String? = nil
    ) {
        _viewModel = StateObject(wrappedValue: LeaderboardViewModel(
            leaderboardService: leaderboardService,
            displayNameProvider: displayNameProvider
        ))
        self.activeUserKey = activeUserKey
    }

    var body: some View {
        VStack(spacing: 0) {
            ScopePicker(scope: Binding(
                get: { viewModel.scope },
                set: { viewModel.scope = $0 }
            ))
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 6)

            ScrollView {
                LazyVStack(spacing: 6) {
                    if viewModel.entries.isEmpty {
                        EmptyState()
                            .padding(.top, 64)
                    } else {
                        ForEach(viewModel.entries) { entry in
                            LeaderboardRow(entry: entry, isMe: entry.userKey == activeUserKey)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.refresh() }
    }
}

// MARK: - Pieces

private struct ScopePicker: View {
    @Binding var scope: LeaderboardScope
    var body: some View {
        Picker("", selection: $scope) {
            ForEach(LeaderboardScope.allCases) { s in
                Text(s.displayName).tag(s)
            }
        }
        .pickerStyle(.segmented)
    }
}

private struct LeaderboardRow: View {
    let entry: LeaderboardEntry
    let isMe: Bool

    private var rankBadgeTone: Color {
        switch entry.rank {
        case 1: return Color(rankHex: Rank.legend.toneHex)
        case 2: return Color(rankHex: Rank.master.toneHex)
        case 3: return Color(rankHex: Rank.captain.toneHex)
        default: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("\(entry.rank)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(entry.rank <= 3 ? rankBadgeTone : .secondary)
                .frame(width: 26, alignment: .trailing)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.displayName)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                RankBadge(rank: entry.rankTier, level: entry.level, size: .compact)
            }

            Spacer(minLength: 8)

            Text("\(entry.points)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isMe
                    ? Color(rankHex: entry.rankTier.toneHex).opacity(0.12)
                    : Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isMe
                        ? Color(rankHex: entry.rankTier.toneHex).opacity(0.6)
                        : Color.clear,
                    lineWidth: 1
                )
        )
    }
}

private struct EmptyState: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "list.number")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.tertiary)
            Text("No scores yet")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Earn XP this week to land on the board.")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
        }
    }
}

#Preview {
    NavigationStack {
        LeaderboardListView(
            leaderboardService: LeaderboardService(ledger: PointsLedgerService()),
            displayNameProvider: { $0 }
        )
    }
}
