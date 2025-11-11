import SwiftUI

struct HomeTopOverlayView: View {
    let user: User
    @Binding var showScoreSheet: Bool
    @Binding var showingSearchView: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                GamificationBadgeView(onTap: { showScoreSheet = true })

                Button(action: { showingSearchView = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        Text("Search")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.systemGray6))
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SettingsView(user: user)) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.systemGray6))
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            Spacer()
        }
    }
}


