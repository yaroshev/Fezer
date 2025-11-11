import SwiftUI

struct GamificationBadgeView: View {
    @ObservedObject private var manager = GamificationManager.shared
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text("\(manager.totalPoints)")
                .font(.headline)
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color(.systemGray6))
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    GamificationBadgeView(onTap: {})
}



