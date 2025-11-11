import SwiftUI

struct MyScoreLeaderboardsSheet: View {
    @ObservedObject private var auth = AuthManager.shared
    var body: some View {
        LeaderboardsContainerView(userKey: auth.currentUser?.id.uuidString ?? "me")
    }
}

#Preview {
    MyScoreLeaderboardsSheet()
}


