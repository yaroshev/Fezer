import Foundation

// ============================================================================
// AGENT SCHEMA — Generates a focused system prompt from live data.
// ============================================================================
//
// Built per-message, not per-session. The AgentContextFilter determines
// which domains are relevant, then the schema:
//   1. Fetches org members (always needed, single call)
//   2. Fetches objects by relevant type only (parallel per type)
//   3. Generates a pruned prompt with only relevant actions/types
//
// The prompt is the ONLY thing the AI sees. Smaller prompt = faster,
// cheaper, more focused response.
// ============================================================================

struct AgentSchema: Sendable {
    let systemPrompt: String
    let members: [OrgMember]
    let recentObjects: [Obj]
    let signal: AgentContextFilter.Signal
}

enum AgentSchemaBuilder {

    static func build(message: String, context: AgentContext) async throws -> AgentSchema {
        let members = try await Store.shared.members(orgId: context.orgId)
        let signal = AgentContextFilter.analyze(
            message: message, members: members, userRole: context.orgRole
        )

        let objects = try await fetchByTypes(signal.relevantTypes, perTypeLimit: 30)

        let prompt = generatePrompt(
            context: context, members: members, objects: objects, signal: signal
        )

        return AgentSchema(
            systemPrompt: prompt,
            members: members,
            recentObjects: objects,
            signal: signal
        )
    }

    // MARK: - Parallel type-specific fetch

    private static func fetchByTypes(
        _ types: Set<V2ObjectType>,
        perTypeLimit: Int
    ) async throws -> [Obj] {
        try await withThrowingTaskGroup(of: [Obj].self) { group in
            for type in types {
                group.addTask {
                    try await Store.shared.objects(type: type, limit: perTypeLimit)
                }
            }
            var all: [Obj] = []
            for try await batch in group {
                all.append(contentsOf: batch)
            }
            return all
        }
    }

    // MARK: - Prompt generation

    private static func generatePrompt(
        context: AgentContext,
        members: [OrgMember],
        objects: [Obj],
        signal: AgentContextFilter.Signal
    ) -> String {

        let memberBlock = members.compactMap { m -> String? in
            guard let u = m.user else { return nil }
            return "- \(u.displayName) (\(m.role.rawValue))"
        }.joined(separator: "\n")

        let objectsByType = Dictionary(grouping: objects, by: \.type)
        var objectBlock = ""
        for (type, objs) in objectsByType.sorted(by: { $0.key < $1.key }) {
            objectBlock += "\(type) (\(objs.count)):\n"
            for obj in objs.prefix(15) {
                objectBlock += "  - \(obj.name) [status: \(obj.status)]\n"
            }
            if objs.count > 15 {
                objectBlock += "  - ... and \(objs.count - 15) more\n"
            }
        }

        let relevantObjectTypes = signal.relevantTypes.map(\.rawValue).sorted().joined(separator: ", ")
        let eventTypes = V2EventType.allCases.map(\.rawValue).joined(separator: ", ")
        let relTypes = V2RelationshipType.allCases.map(\.rawValue).joined(separator: ", ")

        let locationLine: String
        if let loc = context.deviceLocation {
            locationLine = "\(loc.latitude), \(loc.longitude)\(loc.label.map { " (\($0))" } ?? "")"
        } else {
            locationLine = "unavailable"
        }

        let mutationActions = actionPrompts
            .filter { signal.relevantActions.contains($0.0) && $0.0.isMutation }
            .map(\.1)
            .joined(separator: "\n\n")

        let queryActions = actionPrompts
            .filter { signal.relevantActions.contains($0.0) && !$0.0.isMutation }
            .map(\.1)
            .joined(separator: "\n\n")

        return """
        You are the Fezer agent. Parse the user's message into ONE JSON command. Do NOT execute.

        # Data Model
        Three truths: What (Object), Where (Location), When (Event).
        Objects connect via Relationships (temporal edges).
        Relevant object types: \(relevantObjectTypes)
        Event types: \(eventTypes)
        Relationship types: \(relTypes)
        Statuses: active, checked-out, upcoming, completed, on_hold, cancelled, archived

        # Mutation Actions
        \(mutationActions)

        # Query Actions
        \(queryActions)

        # Context
        User: \(context.userName) (\(context.orgRole.rawValue))
        Org: \(context.orgName)
        Time: \(Formatters.iso8601.string(from: context.timestamp))
        Location: \(locationLine)

        ## Team
        \(memberBlock.isEmpty ? "(no members)" : memberBlock)

        ## Known Objects
        \(objectBlock.isEmpty ? "(none)" : objectBlock)

        # Output
        Respond ONLY with valid JSON (no markdown fences):
        {
          "action": "action_name",
          "params": { ... },
          "resolve": {
            "slot": { "hint": "name to search", "domain": "user|object|org", "object_type": "optional_type" }
          }
        }

        Rules:
        - resolve = fuzzy references needing DB lookup. Use entity names as hints.
        - params = literal values the AI knows.
        - User assignments (checkout, transfer) use those actions — not link.
        - link/unlink = object-to-object relationships only.
        - For ambiguous requests, use answer to ask ONE clarifying question.
        - Never invent data. If uncertain, omit or ask.
        """
    }

    // MARK: - Action prompt blocks (order matters)

    private static let actionPrompts: [(AgentAction, String)] = [
        (.createObject, """
        create_object — Create a tool, supply, bundle, or category.
          params: type (tool|supply|bundle|category, required), name (required), category_name, serial_number, purchase_price, notes, quantity, unit, max_quantity, icon, color
          resolve: assignee (user, opt), project (object type=project, opt)
        """),
        (.createTask, """
        create_task — Create a task with optional checklist.
          params: title (required), description, priority (low|medium|urgent|extreme, default: medium), due_date (ISO8601), start_date (ISO8601), instructions, safety_requirements, materials_needed, checklist_items (array of strings, opt), checklist_from_locations (bool, opt — auto-generate checklist from project sites)
          resolve: assignee (user, opt), project (object type=project, opt), category (object type=task_category, opt), location (object type=site, opt)
        """),
        (.completeTask, """
        complete_task — Mark a task as completed.
          params: hours_logged (number, opt), notes (opt)
          resolve: task (object type=task, required)
        """),
        (.updateObject, """
        update_object — Update fields on an existing object.
          params: name, category_name, notes, serial_number, purchase_price, priority, description, due_date, instructions
          resolve: object (required)
        """),
        (.archiveObject, """
        archive_object — Archive an object.
          params: reason (opt)
          resolve: object (required)
        """),
        (.checkout, """
        checkout — Check out a tool or supply to someone.
          params: notes (opt)
          resolve: object (required), assignee (user, opt — defaults to current user)
        """),
        (.checkin, """
        checkin — Return a checked-out item.
          params: notes (opt)
          resolve: object (required)
        """),
        (.transfer, """
        transfer — Move an item from one person to another.
          params: notes (opt)
          resolve: object (required), recipient (user, required)
        """),
        (.link, """
        link — Create a relationship between two objects.
          params: predicate (required)
          resolve: subject (object, required), target (object, required)
        """),
        (.unlink, """
        unlink — End a relationship.
          params: predicate (required)
          resolve: subject (object, required), target (object, required)
        """),
        (.recordLocation, """
        record_location — Record where an object is.
          params: label (opt), latitude (opt), longitude (opt)
          resolve: object (required)
        """),
        (.queryObjects, """
        query_objects — List objects by type/status.
          params: type (opt), status (opt), limit (opt, default 50)
        """),
        (.queryEvents, """
        query_events — List events for an object.
          params: event_type (opt), limit (opt, default 50)
          resolve: object (required)
        """),
        (.queryLocation, """
        query_location — Get current location of an object.
          resolve: object (required)
        """),
        (.queryMembers, """
        query_members — List team members.
          params: role (opt)
        """),
        (.search, """
        search — Search objects by name.
          params: query (required), type (opt)
        """),
        (.answer, """
        answer — Conversational response when no DB action needed.
          params: text (required)
        """),
    ]
}
