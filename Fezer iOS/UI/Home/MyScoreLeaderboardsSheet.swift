import SwiftUI

struct MyScoreLeaderboardsSheet: View {
    @ObservedObject private var auth = AuthManager.shared

    var body: some View {
        let me = auth.currentUser
        LeaderboardsContainerView(
            userKey: me?.id.uuidString ?? "me",
            displayNameProvider: { key in
                if let me, key == me.id.uuidString {
                    return me.displayName.isEmpty ? "You" : me.displayName
                }
                return Self.shortName(for: key)
            }
        )
    }

    /// Truncated key (`a1b2…f5`) until a real directory lookup is plumbed in.
    private static func shortName(for key: String) -> String {
        guard key.count > 10 else { return key }
        let prefix = key.prefix(4)
        let suffix = key.suffix(4)
        return "\(prefix)…\(suffix)"
    }
}

#Preview {
    MyScoreLeaderboardsSheet()
}
