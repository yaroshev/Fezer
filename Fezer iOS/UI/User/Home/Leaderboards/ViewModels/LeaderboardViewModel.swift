import Foundation

final class LeaderboardViewModel: ObservableObject {
    @Published private(set) var entries: [LeaderboardEntry] = []

    private let leaderboardService: LeaderboardService
    private let displayNameProvider: (String) -> String

    init(leaderboardService: LeaderboardService, displayNameProvider: @escaping (String) -> String) {
        self.leaderboardService = leaderboardService
        self.displayNameProvider = displayNameProvider
        refresh()
    }

    func refresh(limit: Int = 20) {
        entries = leaderboardService.leaderboard(displayNameForUser: displayNameProvider, limit: limit)
    }
}


