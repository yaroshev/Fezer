import Foundation

// ============================================================================
// AGENT EXECUTOR — Runs approved plans through Store + handles queries.
// ============================================================================
//
// Mutations: iterates plan steps, writes through Store, enforces Constitution.
// Queries: reads through Store, returns typed results.
//
// Every write goes through Store.shared — no raw Supabase, no bypasses.
// EventEnforcement merges device location into event payloads.
// ============================================================================

enum AgentExecutor {

    // MARK: - Execute mutation plan

    static func execute(_ plan: AgentPlan, context: AgentContext) async -> AgentResult {
        var outcomes: [AgentResult.StepOutcome] = []

        for step in plan.steps {
            do {
                switch step.operation {
                case .insertObject(let obj):
                    try await Store.shared.insert(obj)

                case .updateObject(let obj):
                    try await Store.shared.update(obj)

                case .deleteObject(let id):
                    try await Store.shared.delete(objectId: id)

                case .insertEvent(let evt):
                    let enforced = try EventEnforcement.enforce(evt, fallbackLocation: context.locationSnapshot)
                    try await Store.shared.insert(enforced)

                case .insertEdge(let edge):
                    try await Store.shared.insert(edge)

                case .closeEdge(let edgeId):
                    try await Store.shared.close(edgeId)

                case .insertLocation(let loc):
                    try await Store.shared.insert(loc)
                }
                outcomes.append(.success(step.id))
            } catch {
                outcomes.append(.failure(step.id, error.localizedDescription))
                break
            }
        }

        return AgentResult(planId: plan.id, outcomes: outcomes)
    }

    // MARK: - Execute query

    static func query(_ resolved: ResolvedIntent, context: AgentContext) async throws -> AgentQueryResult {
        switch resolved.action {
        case .queryObjects:
            let type = resolved.params.string("type").flatMap(V2ObjectType.init(rawValue:))
            let limit = resolved.params.int("limit") ?? 50
            let objects = try await Store.shared.objects(type: type, limit: limit)
            return objects.isEmpty ? .empty("No objects found.") : .objects(objects)

        case .queryEvents:
            guard let objectId = resolved.resolved["object"]?.uuid else {
                return .empty("No object specified for event query.")
            }
            let evtType = resolved.params.string("event_type").flatMap(V2EventType.init(rawValue:))
            let limit = resolved.params.int("limit") ?? 50
            let events = try await Store.shared.events(objectId: objectId, type: evtType, limit: limit)
            return events.isEmpty ? .empty("No events found.") : .events(events)

        case .queryLocation:
            guard let objectId = resolved.resolved["object"]?.uuid else {
                return .empty("No object specified for location query.")
            }
            if let loc = try await Store.shared.currentLocation(objectId: objectId) {
                return .locations([loc])
            }
            return .empty("No location recorded.")

        case .queryMembers:
            let members = try await Store.shared.members(orgId: context.orgId)
            if let roleFilter = resolved.params.string("role"),
               let role = OrgRole(rawValue: roleFilter) {
                let filtered = members.filter { $0.role == role }
                return filtered.isEmpty ? .empty("No \(roleFilter) members.") : .members(filtered)
            }
            return members.isEmpty ? .empty("No team members found.") : .members(members)

        case .search:
            guard let query = resolved.params.string("query") else {
                return .empty("No search query provided.")
            }
            let type = resolved.params.string("type").flatMap(V2ObjectType.init(rawValue:))
            let objects = try await Store.shared.searchObjects(query: query, type: type, limit: 20)
            return objects.isEmpty ? .empty("No results for '\(query)'.") : .objects(objects)

        case .answer:
            let text = resolved.params.string("text") ?? "I'm not sure how to help with that."
            return .answer(text)

        default:
            return .empty("Unsupported query: \(resolved.action.rawValue)")
        }
    }
}
