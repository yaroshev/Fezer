import Foundation

public struct PointsRulesCatalog {
    public static let shared = PointsRulesCatalog()

    public let rulesByType: [PointsEventType: PointsRule]

    public init(customRules: [PointsRule] = []) {
        var defaults: [PointsEventType: PointsRule] = [
            .clockInOnTime: PointsRule(type: .clockInOnTime, points: 2),
            .taskCompleted: PointsRule(type: .taskCompleted, points: 2),
            .receivedThumbsUp: PointsRule(type: .receivedThumbsUp, points: 1),
            .firstLogin: PointsRule(type: .firstLogin, points: 5, isOneTime: true)
        ]
        for rule in customRules {
            defaults[rule.type] = rule
        }
        self.rulesByType = defaults
    }

    public func rule(for type: PointsEventType) -> PointsRule? {
        if case let .custom(key) = type {
            return rulesByType[.custom(key: key)]
        }
        return rulesByType[type]
    }
}


