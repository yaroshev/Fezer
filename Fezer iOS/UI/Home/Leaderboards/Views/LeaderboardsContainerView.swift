import SwiftUI

/// Three-tab progression hub presented from the home top-trailing entry button.
/// `Score · Leaderboard · Quests`. Uses a top-aligned segmented control rather than
/// a `TabView` to keep the chrome neutral and quick to dismiss.
///
/// The "Rules" tab was retired: it was a static catalog (informational, not actionable).
/// `Quests` replaces it — same surface, but every row is a goal you can chase, with live
/// progress, auto-claim, and a reward chip.
struct LeaderboardsContainerView: View {
    private let userKey: String
    private let ledger: PointsLedgerService
    private let leaderboardService: LeaderboardService
    private let displayNameProvider: (String) -> String

    @State private var section: Section = .score

    private enum Section: String, CaseIterable, Identifiable {
        case score, leaderboard, quests
        var id: String { rawValue }
        var title: String {
            switch self {
            case .score:       return "My Score"
            case .leaderboard: return "Leaderboard"
            case .quests:      return "Quests"
            }
        }
    }

    init(
        userKey: String,
        ledger: PointsLedgerService? = nil,
        displayNameProvider: ((String) -> String)? = nil
    ) {
        self.userKey = userKey
        let resolved = ledger ?? GamificationManager.shared.ledger
        self.ledger = resolved
        self.leaderboardService = LeaderboardService(ledger: resolved)
        self.displayNameProvider = displayNameProvider ?? { $0 }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $section) {
                    ForEach(Section.allCases) { s in
                        Text(s.title).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 4)

                switch section {
                case .score:
                    MyScoreView(userKey: userKey, ledger: ledger)
                case .leaderboard:
                    LeaderboardListView(
                        leaderboardService: leaderboardService,
                        displayNameProvider: displayNameProvider,
                        activeUserKey: userKey
                    )
                case .quests:
                    QuestsView()
                }
            }
            .background(Color(.systemGroupedBackground))
        }
    }
}

// MARK: - Legacy rules surface (kept for reference; no longer routed in the UI)

private struct PointsRulesView: View {
    private let catalog = PointsRulesCatalog.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                rulesCard
                multipliersCard
                explainerCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Rules")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Earn XP")
            VStack(spacing: 0) {
                ForEach(Array(catalog.rules.enumerated()), id: \.element.id) { idx, rule in
                    ruleRow(rule)
                    if idx < catalog.rules.count - 1 {
                        Divider().padding(.leading, 44)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var multipliersCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Multipliers")
            VStack(spacing: 0) {
                ForEach(Array(catalog.multipliers.enumerated()), id: \.element.id) { idx, m in
                    HStack(alignment: .top, spacing: 12) {
                        Text(m.title)
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 80, alignment: .leading)
                        Text(m.detail)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    if idx < catalog.multipliers.count - 1 {
                        Divider().padding(.leading, 14)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var explainerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Anti-abuse")
                .font(.system(size: 13, weight: .semibold))
            Text("XP is paid once per real action. Self-completed work counts less than approved work. Hours, comments, and proof are capped to prevent gaming.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 6)
            .padding(.leading, 4)
    }

    private func ruleRow(_ rule: PointsRulesCatalog.Rule) -> some View {
        HStack(spacing: 12) {
            Image(systemName: rule.icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(0.06)))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(rule.title)
                        .font(.system(size: 13, weight: .semibold))
                    if rule.isOneTime {
                        Text("once")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.secondary.opacity(0.18), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                }
                Text(rule.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Text(rule.baseXP > 0 ? "+\(rule.baseXP)" : "var")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(rule.baseXP > 0 ? .green : .secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

#Preview {
    LeaderboardsContainerView(userKey: "preview")
}
