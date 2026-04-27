import Foundation

// ============================================================================
// AGENT CONTEXT FILTER — Deterministic relevance filter.
// ============================================================================
//
// Runs BEFORE anything hits the AI. Scans the user's message for keywords
// and member names to determine which domains (inventory, work, project,
// people) are relevant. Zero-cost, zero-latency, pure string matching.
//
// The signal drives:
//   1. Which object types to fetch (no wasted DB reads)
//   2. Which actions to include in the prompt (smaller context window)
//   3. Whether the message is likely a query or mutation
//
// If nothing matches → all domains activate (safe fallback).
// ============================================================================

enum AgentContextFilter {

    // MARK: - Output

    struct Signal: Sendable {
        let domains: Set<Domain>
        let relevantTypes: Set<V2ObjectType>
        let relevantActions: Set<AgentAction>
        let isLikelyQuery: Bool
    }

    enum Domain: Hashable, Sendable {
        case inventory
        case work
        case project
        case people
    }

    // MARK: - Analyze

    static func analyze(
        message: String,
        members: [OrgMember],
        userRole: OrgRole
    ) -> Signal {
        let lower = message.lowercased()
        var domains: Set<Domain> = []

        if inventoryTerms.contains(where: { lower.contains($0) }) { domains.insert(.inventory) }
        if workTerms.contains(where: { lower.contains($0) }) { domains.insert(.work) }
        if projectTerms.contains(where: { lower.contains($0) }) { domains.insert(.project) }
        if peopleTerms.contains(where: { lower.contains($0) }) { domains.insert(.people) }

        for m in members {
            guard let u = m.user,
                  let first = u.firstName?.lowercased(),
                  !first.isEmpty, first.count >= 3 else { continue }
            if lower.contains(first) {
                domains.insert(.people)
                break
            }
        }

        if domains.isEmpty {
            domains = [.inventory, .work, .project, .people]
        }

        if domains.contains(.people) && domains.count == 1 {
            domains.insert(.work)
        }

        if domains.contains(.work) && !domains.contains(.project) {
            domains.insert(.project)
        }

        let isQuery = queryIndicators.contains(where: { lower.contains($0) })
                      || lower.hasSuffix("?")

        return Signal(
            domains: domains,
            relevantTypes: typesFor(domains),
            relevantActions: actionsFor(domains),
            isLikelyQuery: isQuery
        )
    }

    // MARK: - Domain → Object Types

    static func typesFor(_ domains: Set<Domain>) -> Set<V2ObjectType> {
        var types: Set<V2ObjectType> = []
        for d in domains {
            switch d {
            case .inventory: types.formUnion([.tool, .supply, .bundle, .category])
            case .work:      types.formUnion([.task, .checklistItem, .taskCategory, .taskTemplate])
            case .project:   types.formUnion([.project, .site, .drawing])
            case .people:    types.formUnion([.team, .position])
            }
        }
        return types
    }

    // MARK: - Domain → Actions

    static func actionsFor(_ domains: Set<Domain>) -> Set<AgentAction> {
        var actions: Set<AgentAction> = [.search, .answer, .queryObjects, .queryMembers]
        for d in domains {
            switch d {
            case .inventory:
                actions.formUnion([.createObject, .updateObject, .archiveObject,
                                   .checkout, .checkin, .transfer,
                                   .queryEvents, .queryLocation])
            case .work:
                actions.formUnion([.createTask, .completeTask, .updateObject,
                                   .archiveObject, .link, .unlink, .queryEvents])
            case .project:
                actions.formUnion([.createObject, .link, .unlink,
                                   .recordLocation, .queryLocation])
            case .people:
                actions.formUnion([.checkout, .transfer, .queryMembers])
            }
        }
        return actions
    }

    // MARK: - Keyword Sets

    private static let inventoryTerms: Set<String> = [
        "tool", "drill", "hammer", "saw", "wrench", "supply", "supplies",
        "material", "bundle", "equipment", "gear", "checkout", "check out",
        "checkin", "check in", "return", "inventory", "stock",
    ]

    private static let workTerms: Set<String> = [
        "task", "todo", "checklist", "inspect", "install", "fix", "repair",
        "verify", "complete", "due", "priority", "deadline", "schedule",
        "assign",
    ]

    private static let projectTerms: Set<String> = [
        "project", "building", "site", "unit", "floor", "room", "zone",
        "area", "location", "door", "window", "wall", "drawing",
    ]

    private static let peopleTerms: Set<String> = [
        "who", "team", "member", "crew", "worker", "person", "people",
        "everyone", "staff",
    ]

    private static let queryIndicators: Set<String> = [
        "what", "where", "who", "how many", "which", "show", "list",
        "find", "any",
    ]
}
