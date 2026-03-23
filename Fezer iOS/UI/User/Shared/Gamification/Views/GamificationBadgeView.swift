import SwiftUI

struct GamificationBadgeView: View {
    @ObservedObject private var manager = GamificationManager.shared
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Text("\(manager.totalPoints)")
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                Text("Score")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    GamificationBadgeView(onTap: {})
}



