import Foundation
import Combine

/// View model that watches `GamificationManager` and exposes a denormalized snapshot
/// of progression state plus recent ledger activity for the **My Score** sheet.
@MainActor
final class ScoreViewModel: ObservableObject {
    @Published private(set) var snapshot: GamificationSnapshot = .empty
    @Published private(set) var recentEntries: [PointsLedgerEntry] = []

    private let userKey: String
    private let ledger: PointsLedgerService
    private let manager: GamificationManager
    private var cancellables: Set<AnyCancellable> = []

    init(userKey: String, ledger: PointsLedgerService, manager: GamificationManager? = nil) {
        self.userKey = userKey
        self.ledger = ledger
        let resolved = manager ?? .shared
        self.manager = resolved
        resolved.$snapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] snap in
                self?.snapshot = snap
            }
            .store(in: &cancellables)
        resolved.$lastEvent
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
        refresh()
    }

    var totalPoints: Int { snapshot.totalXP } // legacy alias

    func refresh() {
        recentEntries = Array(ledger.ledger(for: userKey).prefix(40))
    }
}
