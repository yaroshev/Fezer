import Foundation

public final class PointsScoringEngine {
    private let rulesCatalog: PointsRulesCatalog
    private let ledger: PointsLedgerService

    public init(rulesCatalog: PointsRulesCatalog = .shared, ledger: PointsLedgerService) {
        self.rulesCatalog = rulesCatalog
        self.ledger = ledger
    }

    @discardableResult
    public func record(event: PointsEvent) -> PointsLedgerEntry? {
        guard let rule = rulesCatalog.rule(for: event.type) else { return nil }

        if rule.isOneTime, ledger.hasReceivedOneTimeAward(userKey: event.userKey, type: event.type) {
            return nil
        }

        let title = PointsScoringEngine.title(for: event.type)
        let details = PointsScoringEngine.details(for: event)

        let entry = PointsLedgerEntry(event: event, pointsAwarded: rule.points, title: title, details: details)
        ledger.append(entry)
        return entry
    }

    private static func title(for type: PointsEventType) -> String {
        switch type {
        case .clockInOnTime: return "Clocked In On Time"
        case .taskCompleted: return "Task Completed"
        case .receivedThumbsUp: return "Received Thumbs Up"
        case .firstLogin: return "First Login"
        case .custom(let key): return key.capitalized
        }
    }

    private static func details(for event: PointsEvent) -> String? {
        switch event.type {
        case .taskCompleted:
            if let task = event.metadata["task"] { return "Task: \(task)" }
            return nil
        case .receivedThumbsUp:
            if let from = event.metadata["from"] { return "From: \(from)" }
            return nil
        default:
            return nil
        }
    }
}


