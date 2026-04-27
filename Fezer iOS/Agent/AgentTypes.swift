import Foundation

// ============================================================================
// AGENT TYPES — Type system for the AI agent pipeline.
// ============================================================================
//
// Pipeline:
//
//   User message
//     + AgentContext (deterministic: who, where, when)
//     + AgentSchema  (live: org members, objects, taxonomy)
//     ↓
//   [AI API — you couple this]
//     ↓
//   AgentIntent (parsed JSON from AI)
//     ↓
//   AgentResolver (fuzzy names → concrete UUIDs via Store)
//     ↓
//   ResolvedIntent
//     ↓
//   ┌─ mutation? → AgentPlanner → AgentPlan → [UI approval] → AgentExecutor → AgentResult
//   └─ query?    → AgentExecutor.query() → AgentQueryResult
//
// The AI boundary is between Schema (input) and Intent (output).
// Everything after Intent is deterministic.
// ============================================================================

// MARK: - Intent (what the AI outputs as JSON)

struct AgentIntent: Codable, Sendable {
    let action: AgentAction
    let params: [String: JSONValue]
    let resolve: [String: AgentRef]?
}

enum AgentAction: String, Codable, CaseIterable, Sendable {
    case createObject  = "create_object"
    case updateObject  = "update_object"
    case archiveObject = "archive_object"
    case createTask    = "create_task"
    case completeTask  = "complete_task"
    case checkout
    case checkin
    case transfer
    case link
    case unlink
    case recordLocation = "record_location"
    case queryObjects  = "query_objects"
    case queryEvents   = "query_events"
    case queryLocation = "query_location"
    case queryMembers  = "query_members"
    case search
    case answer

    var isMutation: Bool {
        switch self {
        case .createObject, .updateObject, .archiveObject,
             .createTask, .completeTask,
             .checkout, .checkin, .transfer,
             .link, .unlink, .recordLocation:
            return true
        case .queryObjects, .queryEvents, .queryLocation,
             .queryMembers, .search, .answer:
            return false
        }
    }
}

struct AgentRef: Codable, Sendable {
    let hint: String
    let domain: RefDomain
    let objectType: String?

    init(hint: String, domain: RefDomain, objectType: String? = nil) {
        self.hint = hint; self.domain = domain; self.objectType = objectType
    }

    enum CodingKeys: String, CodingKey {
        case hint, domain
        case objectType = "object_type"
    }
}

enum RefDomain: String, Codable, Sendable {
    case user, object, org
}

// MARK: - Resolution

struct ResolvedIntent: Sendable {
    let action: AgentAction
    let params: [String: JSONValue]
    let resolved: [String: ResolvedValue]

    var needsDisambiguation: Bool {
        resolved.values.contains { !$0.isTerminal }
    }

    var ambiguities: [String: [AgentCandidate]] {
        resolved.compactMapValues {
            if case .ambiguous(let c) = $0 { return c }
            return nil
        }
    }

    var failures: [String: String] {
        resolved.compactMapValues {
            if case .notFound(let q) = $0 { return q }
            return nil
        }
    }
}

enum ResolvedValue: Sendable {
    case id(UUID, displayName: String)
    case ambiguous([AgentCandidate])
    case notFound(query: String)

    var isTerminal: Bool {
        if case .id = self { return true }
        return false
    }

    var uuid: UUID? {
        if case .id(let id, _) = self { return id }
        return nil
    }

    var displayName: String? {
        if case .id(_, let n) = self { return n }
        return nil
    }
}

struct AgentCandidate: Identifiable, Sendable {
    let id: UUID
    let name: String
    let type: String
    let detail: String?

    init(id: UUID, name: String, type: String, detail: String? = nil) {
        self.id = id; self.name = name; self.type = type; self.detail = detail
    }
}

// MARK: - Plan (presented to user before execution)

struct AgentPlan: Identifiable, Sendable {
    let id: UUID
    let summary: String
    let steps: [AgentStep]
    let resolvedIntent: ResolvedIntent

    init(summary: String, steps: [AgentStep], resolvedIntent: ResolvedIntent) {
        self.id = UUID(); self.summary = summary
        self.steps = steps; self.resolvedIntent = resolvedIntent
    }
}

struct AgentStep: Identifiable, Sendable {
    let id: UUID
    let operation: StepOperation
    let description: String

    init(operation: StepOperation, description: String) {
        self.id = UUID(); self.operation = operation; self.description = description
    }
}

enum StepOperation: Sendable {
    case insertObject(Obj)
    case updateObject(Obj)
    case deleteObject(UUID)
    case insertEvent(Evt)
    case insertEdge(Edge)
    case closeEdge(UUID)
    case insertLocation(Loc)
}

// MARK: - Result (after execution)

struct AgentResult: Sendable {
    let planId: UUID
    let outcomes: [StepOutcome]

    var succeeded: Bool { outcomes.allSatisfy(\.succeeded) }

    struct StepOutcome: Identifiable, Sendable {
        let id: UUID
        let succeeded: Bool
        let error: String?

        static func success(_ stepId: UUID) -> Self {
            .init(id: stepId, succeeded: true, error: nil)
        }
        static func failure(_ stepId: UUID, _ error: String) -> Self {
            .init(id: stepId, succeeded: false, error: error)
        }
    }
}

// MARK: - Query Result

enum AgentQueryResult: Sendable {
    case objects([Obj])
    case events([Evt])
    case locations([Loc])
    case members([OrgMember])
    case answer(String)
    case empty(String)
}

// MARK: - Response (full agent output — either plan, query, or needs input)

enum AgentResponse: Sendable {
    case plan(AgentPlan)
    case queryResult(AgentQueryResult)
    case disambiguation(ResolvedIntent)
    case error(String)
}

// MARK: - Errors

enum AgentPlanError: LocalizedError {
    case missingParam(String)
    case unresolvedRef(String)
    case objectNotFound(UUID)
    case notAMutation(AgentAction)
    case noChanges
    case edgeNotFound

    var errorDescription: String? {
        switch self {
        case .missingParam(let p): return "Missing required parameter: \(p)"
        case .unresolvedRef(let r): return "Unresolved reference: \(r)"
        case .objectNotFound(let id): return "Object not found: \(id.uuidString.prefix(8))"
        case .notAMutation(let a): return "\(a.rawValue) is not a mutation action"
        case .noChanges: return "No changes specified"
        case .edgeNotFound: return "No active relationship found to remove"
        }
    }
}
