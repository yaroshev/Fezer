import Foundation
import SwiftUI

@MainActor
final class GamificationManager: ObservableObject {
    static let shared = GamificationManager()

    @Published private(set) var totalPoints: Int = 0

    let ledger: PointsLedgerService
    private let engine: PointsScoringEngine
    private var currentUserKey: String?

    private init() {
        self.ledger = PointsLedgerService()
        self.engine = PointsScoringEngine(ledger: ledger)
        if let user = AuthManager.shared.currentUser {
            setAuthenticatedUser(user.id)
        }
    }

    func setAuthenticatedUser(_ userId: UUID?) {
        guard let userId else {
            currentUserKey = nil
            totalPoints = 0
            return
        }
        let key = userId.uuidString
        currentUserKey = key
        loadFromDisk(for: key)
        recompute()
        recordFirstLoginIfNeeded()
    }

    func recordFirstLoginIfNeeded() {
        guard let key = currentUserKey else { return }
        if !ledger.hasReceivedOneTimeAward(userKey: key, type: .firstLogin) {
            _ = engine.record(event: PointsEvent(userKey: key, type: .firstLogin))
            persist()
            recompute()
        }
    }

    func recordClockInOnTime() {
        guard let key = currentUserKey else { return }
        _ = engine.record(event: PointsEvent(userKey: key, type: .clockInOnTime))
        persist()
        recompute()
    }

    func recordTaskCompleted(taskTitle: String? = nil) {
        guard let key = currentUserKey else { return }
        var metadata: [String: String] = [:]
        if let title = taskTitle, !title.isEmpty { metadata["task"] = title }
        _ = engine.record(event: PointsEvent(userKey: key, type: .taskCompleted, metadata: metadata))
        persist()
        recompute()
    }

    func recordThumbsUp(from: String? = nil) {
        guard let key = currentUserKey else { return }
        var metadata: [String: String] = [:]
        if let from, !from.isEmpty { metadata["from"] = from }
        _ = engine.record(event: PointsEvent(userKey: key, type: .receivedThumbsUp, metadata: metadata))
        persist()
        recompute()
    }

    func refresh() {
        recompute()
    }

    private func recompute() {
        if let key = currentUserKey {
            totalPoints = ledger.userScore(userKey: key)
        } else {
            totalPoints = 0
        }
    }

    // MARK: - Persistence
    private let storageKeyPrefix = "gamification.ledger.v1."

    private func persist() {
        guard let key = currentUserKey else { return }
        let entries = ledger.ledger(for: key)
        let dto = entries.map { CodableLedgerEntry(from: $0) }
        if let data = try? JSONEncoder().encode(dto) {
            UserDefaults.standard.set(data, forKey: storageKeyPrefix + key)
        }
    }

    private func loadFromDisk(for userKey: String) {
        if !ledger.ledger(for: userKey).isEmpty { return }
        guard let data = UserDefaults.standard.data(forKey: storageKeyPrefix + userKey) else { return }
        if let arr = try? JSONDecoder().decode([CodableLedgerEntry].self, from: data) {
            for dto in arr {
                ledger.append(dto.toLedgerEntry())
            }
        }
    }
}



