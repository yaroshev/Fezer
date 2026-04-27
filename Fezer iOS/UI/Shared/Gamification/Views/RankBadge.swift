import SwiftUI

/// Compact rank chip — premium, neutral. Use anywhere a user is identified
/// (profile rows, leaderboard entries, completion confirmations).
struct RankBadge: View {
    let rank: Rank
    let level: Int
    var size: Size = .standard

    enum Size { case compact, standard, large

        var height: CGFloat {
            switch self { case .compact: return 18; case .standard: return 22; case .large: return 28 }
        }
        var radius: CGFloat {
            switch self { case .compact: return 5; case .standard: return 6; case .large: return 8 }
        }
        var titleFont: Font {
            switch self {
            case .compact:  return .system(size: 10, weight: .semibold)
            case .standard: return .system(size: 11, weight: .semibold)
            case .large:    return .system(size: 13, weight: .semibold)
            }
        }
        var levelFont: Font {
            switch self {
            case .compact:  return .system(size: 10, weight: .bold, design: .rounded)
            case .standard: return .system(size: 11, weight: .bold, design: .rounded)
            case .large:    return .system(size: 13, weight: .bold, design: .rounded)
            }
        }
    }

    private var tone: Color { Color(rankHex: rank.toneHex) }

    var body: some View {
        HStack(spacing: 4) {
            Text("Lv \(level)")
                .font(size.levelFont)
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(tone, in: RoundedRectangle(cornerRadius: size.radius - 2, style: .continuous))
            Text(rank.title)
                .font(size.titleFont)
                .foregroundStyle(.primary)
                .padding(.trailing, 6)
        }
        .frame(height: size.height)
        .background(tone.opacity(0.10), in: RoundedRectangle(cornerRadius: size.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                .strokeBorder(tone.opacity(0.35), lineWidth: 0.5)
        )
        .accessibilityElement()
        .accessibilityLabel(Text("\(rank.title), level \(level)"))
    }
}

#Preview {
    VStack(spacing: 12) {
        ForEach(Rank.allCases, id: \.self) { r in
            RankBadge(rank: r, level: r.minLevel)
        }
    }
    .padding()
}
