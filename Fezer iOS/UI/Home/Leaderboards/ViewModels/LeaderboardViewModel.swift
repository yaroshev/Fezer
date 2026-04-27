import Foundation
import Combine

@MainActor
final class LeaderboardViewModel: ObservableObject {
    @Published private(set) var entries: [LeaderboardEntry] = []
    @Published var scope: LeaderboardScope = .week {
        didSet { refresh() }
    }

    private let leaderboardService: LeaderboardService
    private let displayNameProvider: (String) -> String
    private let manager: GamificationManager
    private var cancellables: Set<AnyCancellable> = []

    init(
        leaderboardService: LeaderboardService,
        displayNameProvider: @escaping (String) -> String,
        manager: GamificationManager? = nil
    ) {
        self.leaderboardService = leaderboardService
        self.displayNameProvider = displayNameProvider
        let resolved = manager ?? .shared
        self.manager = resolved
        resolved.$lastEvent
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        refresh()
    }

    func refresh(limit: Int = 50) {
        entries = leaderboardService.leaderboard(
            scope: scope,
            displayNameForUser: displayNameProvider,
            limit: limit
        )
    }
}
