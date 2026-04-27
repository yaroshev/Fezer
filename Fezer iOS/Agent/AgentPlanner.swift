import Foundation

// ============================================================================
// AGENT PLANNER — Turns a resolved intent into an execution plan.
// ============================================================================
//
// Maps user-level actions to V2 graph operations:
//   createObject  → insert Obj + Evt(created) + Loc
//   createTask    → insert Obj(task) + Evt(created) + Evt(assignment)
//                   + checklist items (literal or from project sites) + Loc
//   completeTask  → update Obj(status) + Evt(completion) + Loc
//   checkout      → update Obj(status) + Evt(checkout) + Loc
//   checkin       → update Obj(status) + Evt(checkin) + Loc
//   transfer      → update Obj(assigned_to) + Evt(transfer) + Loc
//   archiveObject → update Obj(archived) + Evt(state_change)
//   updateObject  → update Obj(fields) + Evt(updated)
//   link          → insert Edge
//   unlink        → close Edge
//   recordLocation→ insert Loc
//
// The plan is a data structure — nothing executes until the Executor runs it.
// ============================================================================

enum AgentPlanner {

    static func plan(
        _ resolved: ResolvedIntent,
        context: AgentContext
    ) async throws -> AgentPlan {
        let (steps, summary): ([AgentStep], String)

        switch resolved.action {
        case .createObject:   (steps, summary) = try planCreateObject(resolved, context)
        case .createTask:     (steps, summary) = try await planCreateTask(resolved, context)
        case .completeTask:   (steps, summary) = try await planCompleteTask(resolved, context)
        case .updateObject:   (steps, summary) = try await planUpdateObject(resolved, context)
        case .archiveObject:  (steps, summary) = try await planArchiveObject(resolved, context)
        case .checkout:       (steps, summary) = try await planCheckout(resolved, context)
        case .checkin:        (steps, summary) = try await planCheckin(resolved, context)
        case .transfer:       (steps, summary) = try await planTransfer(resolved, context)
        case .link:           (steps, summary) = try planLink(resolved, context)
        case .unlink:         (steps, summary) = try await planUnlink(resolved, context)
        case .recordLocation: (steps, summary) = try planRecordLocation(resolved, context)
        default:              throw AgentPlanError.notAMutation(resolved.action)
        }

        return AgentPlan(summary: summary, steps: steps, resolvedIntent: resolved)
    }

    // MARK: - Create Object

    private static func planCreateObject(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) throws -> ([AgentStep], String) {
        guard let typeStr = intent.params.string("type"),
              let objType = V2ObjectType(rawValue: typeStr) else {
            throw AgentPlanError.missingParam("type")
        }
        guard let name = intent.params.string("name") else {
            throw AgentPlanError.missingParam("name")
        }

        let objectId = UUID()
        let assigneeId = intent.resolved["assignee"]?.uuid
        let projectId = intent.resolved["project"]?.uuid

        let obj: Obj
        switch objType {
        case .tool:
            obj = .tool(
                id: objectId, name: name, orgId: ctx.orgId,
                assignedTo: assigneeId,
                category: intent.params.string("category_name"),
                purchasePrice: intent.params.double("purchase_price"),
                serialNumber: intent.params.string("serial_number"),
                projectId: projectId,
                createdBy: ctx.userId
            )
        case .supply:
            obj = .supply(
                id: objectId, name: name, orgId: ctx.orgId,
                category: intent.params.string("category_name"),
                purchasePrice: intent.params.double("purchase_price"),
                quantity: intent.params.int("quantity") ?? 0,
                unit: intent.params.string("unit"),
                maxQuantity: intent.params.int("max_quantity"),
                createdBy: ctx.userId
            )
        case .bundle:
            obj = .bundle(
                id: objectId, name: name, orgId: ctx.orgId,
                icon: intent.params.string("icon"),
                createdBy: ctx.userId
            )
        case .category:
            obj = .category(
                id: objectId, name: name, orgId: ctx.orgId,
                color: intent.params.string("color"),
                icon: intent.params.string("icon"),
                createdBy: ctx.userId
            )
        default:
            var meta: [String: JSONValue] = ["qr_code": .string("OBJ-\(objectId.shortUUID)")]
            if let notes = intent.params.string("notes") { meta["notes"] = .string(notes) }
            obj = Obj(id: objectId, orgId: ctx.orgId, type: objType,
                      name: name, meta: .compact(meta), createdBy: ctx.userId)
        }

        var steps: [AgentStep] = [
            AgentStep(operation: .insertObject(obj),
                      description: "Create \(objType.rawValue) '\(name)'")
        ]

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .created, actorId: ctx.userId,
                                        payload: .compact(["name": .string(name),
                                                           "type": .string(objType.rawValue)]))),
            description: "Record creation event"
        ))

        appendLocationStep(objectId: objectId, ctx: ctx, steps: &steps, label: "initial location")

        let assigneeNote = intent.resolved["assignee"]?.displayName.map { " assigned to \($0)" } ?? ""
        return (steps, "Create \(objType.rawValue) '\(name)'\(assigneeNote)")
    }

    // MARK: - Create Task

    private static func planCreateTask(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let title = intent.params.string("title") ?? intent.params.string("name") else {
            throw AgentPlanError.missingParam("title")
        }

        let taskId = UUID()
        let assigneeId = intent.resolved["assignee"]?.uuid
        let projectId = intent.resolved["project"]?.uuid
        let categoryId = intent.resolved["category"]?.uuid
        let locationId = intent.resolved["location"]?.uuid

        let task = Obj.task(
            id: taskId, title: title, orgId: ctx.orgId,
            description: intent.params.string("description"),
            priority: intent.params.string("priority") ?? "medium",
            status: .upcoming,
            assignedTo: assigneeId,
            projectId: projectId,
            categoryId: categoryId,
            locationId: locationId,
            startDate: intent.params.date("start_date"),
            dueDate: intent.params.date("due_date"),
            estimatedHours: intent.params.double("estimated_hours"),
            safetyRequirements: intent.params.string("safety_requirements"),
            materialsNeeded: intent.params.string("materials_needed"),
            instructions: intent.params.string("instructions"),
            dependencies: intent.params.string("dependencies"),
            createdBy: ctx.userId
        )

        var steps: [AgentStep] = [
            AgentStep(operation: .insertObject(task), description: "Create task '\(title)'")
        ]

        steps.append(AgentStep(
            operation: .insertEvent(Evt(
                objectId: taskId, orgId: ctx.orgId,
                type: .created, actorId: ctx.userId,
                payload: .compact([
                    "name": .string(title),
                    "type": .string("task"),
                    "priority": .string(intent.params.string("priority") ?? "medium"),
                ])
            )),
            description: "Record creation event"
        ))

        if let assigneeId {
            let assigneeName = intent.resolved["assignee"]?.displayName ?? "User"
            steps.append(AgentStep(
                operation: .insertEvent(Evt(
                    objectId: taskId, orgId: ctx.orgId,
                    type: .assignment, actorId: ctx.userId,
                    payload: .compact([
                        "assigned_to": .string(assigneeId.uuidString),
                        "assigned_to_name": .string(assigneeName),
                    ])
                )),
                description: "Assign to \(assigneeName)"
            ))
        }

        appendLocationStep(objectId: taskId, ctx: ctx, steps: &steps, label: "task location")

        var checklistCount = 0

        let literalItems = intent.params["checklist_items"]?.stringArray ?? []
        for (i, text) in literalItems.enumerated() {
            appendChecklistStep(
                text: text, taskId: taskId, sortOrder: i,
                assigneeId: assigneeId, ctx: ctx, steps: &steps
            )
            checklistCount += 1
        }

        if intent.params.bool("checklist_from_locations") == true, let projectId {
            let sites = try await Store.shared.objectsForProject(projectId, type: .site)
            let template = intent.params.string("checklist_template") ?? "Check {location}"
            for (i, site) in sites.enumerated() {
                let text = template.replacingOccurrences(of: "{location}", with: site.name)
                appendChecklistStep(
                    text: text, taskId: taskId, sortOrder: literalItems.count + i,
                    assigneeId: assigneeId, ctx: ctx, steps: &steps
                )
                checklistCount += 1
            }
        }

        if let projectId {
            steps.append(AgentStep(
                operation: .insertEdge(Edge(
                    subjectId: taskId, predicate: .belongsToProject,
                    targetId: projectId, orgId: ctx.orgId, createdBy: ctx.userId
                )),
                description: "Link task to project"
            ))
        }

        let assigneeNote = intent.resolved["assignee"]?.displayName.map { " → \($0)" } ?? ""
        let checklistNote = checklistCount > 0 ? " with \(checklistCount) checklist items" : ""
        return (steps, "Create task '\(title)'\(assigneeNote)\(checklistNote)")
    }

    // MARK: - Complete Task

    private static func planCompleteTask(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let taskId = intent.resolved["task"]?.uuid else {
            throw AgentPlanError.unresolvedRef("task")
        }
        guard var task = try await Store.shared.object(id: taskId) else {
            throw AgentPlanError.objectNotFound(taskId)
        }

        task.status = V2ObjectStatus.completed.rawValue
        task.completedAt = ctx.timestamp
        task.progress = 1.0
        if let hours = intent.params.double("hours_logged") {
            task.actualHours = hours
        }

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(task),
                      description: "Mark '\(task.name)' as completed")
        ]

        var payload: [String: JSONValue] = [
            "completed_by": .string(ctx.userId.uuidString),
            "completed_by_name": .string(ctx.userName),
        ]
        if let hours = intent.params.double("hours_logged") {
            payload["hours_logged"] = .number(hours)
        }
        if let notes = intent.params.string("notes") {
            payload["notes"] = .string(notes)
        }

        steps.append(AgentStep(
            operation: .insertEvent(Evt(
                objectId: taskId, orgId: ctx.orgId,
                type: .completion, actorId: ctx.userId,
                payload: .compact(payload)
            )),
            description: "Record completion event"
        ))

        appendLocationStep(objectId: taskId, ctx: ctx, steps: &steps, label: "completion location")

        let hoursNote = intent.params.double("hours_logged").map { " (\($0)h)" } ?? ""
        return (steps, "Complete '\(task.name)'\(hoursNote)")
    }

    // MARK: - Checkout

    private static func planCheckout(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }
        guard var obj = try await Store.shared.object(id: objectId) else {
            throw AgentPlanError.objectNotFound(objectId)
        }

        let assigneeId = intent.resolved["assignee"]?.uuid ?? ctx.userId
        let assigneeName = intent.resolved["assignee"]?.displayName ?? ctx.userName

        obj.status = ItemStatus.checkedOut.rawValue
        obj.assignedTo = assigneeId

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(obj),
                      description: "Set '\(obj.name)' status to checked out")
        ]

        var payload: [String: JSONValue] = [
            "assigned_to": .string(assigneeId.uuidString),
            "assigned_to_name": .string(assigneeName),
        ]
        if let notes = intent.params.string("notes") { payload["notes"] = .string(notes) }

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .checkout, actorId: ctx.userId,
                                        payload: .compact(payload))),
            description: "Record checkout event"
        ))

        appendLocationStep(objectId: objectId, ctx: ctx, steps: &steps, label: "checkout location")

        return (steps, "Check out '\(obj.name)' to \(assigneeName)")
    }

    // MARK: - Checkin

    private static func planCheckin(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }
        guard var obj = try await Store.shared.object(id: objectId) else {
            throw AgentPlanError.objectNotFound(objectId)
        }

        obj.status = V2ObjectStatus.active.rawValue
        obj.assignedTo = nil

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(obj),
                      description: "Set '\(obj.name)' status to available")
        ]

        var payload: [String: JSONValue] = [:]
        if let notes = intent.params.string("notes") { payload["notes"] = .string(notes) }

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .checkin, actorId: ctx.userId,
                                        payload: .compact(payload))),
            description: "Record check-in event"
        ))

        appendLocationStep(objectId: objectId, ctx: ctx, steps: &steps, label: "check-in location")

        return (steps, "Check in '\(obj.name)'")
    }

    // MARK: - Transfer

    private static func planTransfer(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }
        guard let recipientId = intent.resolved["recipient"]?.uuid else {
            throw AgentPlanError.unresolvedRef("recipient")
        }
        guard var obj = try await Store.shared.object(id: objectId) else {
            throw AgentPlanError.objectNotFound(objectId)
        }

        let recipientName = intent.resolved["recipient"]?.displayName ?? "User"
        let previousAssignee = obj.assignedTo

        obj.assignedTo = recipientId

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(obj),
                      description: "Transfer '\(obj.name)' to \(recipientName)")
        ]

        var payload: [String: JSONValue] = [
            "to_user_id": .string(recipientId.uuidString),
            "to_user_name": .string(recipientName),
        ]
        if let prev = previousAssignee { payload["from_user_id"] = .string(prev.uuidString) }
        if let notes = intent.params.string("notes") { payload["notes"] = .string(notes) }

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .transfer, actorId: ctx.userId,
                                        payload: .compact(payload))),
            description: "Record transfer event"
        ))

        appendLocationStep(objectId: objectId, ctx: ctx, steps: &steps, label: "transfer location")

        return (steps, "Transfer '\(obj.name)' to \(recipientName)")
    }

    // MARK: - Archive

    private static func planArchiveObject(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }
        guard var obj = try await Store.shared.object(id: objectId) else {
            throw AgentPlanError.objectNotFound(objectId)
        }

        let reason = intent.params.string("reason")
        obj.status = V2ObjectStatus.archived.rawValue
        obj.archivedAt = ctx.timestamp
        if let reason { obj.archiveReason = reason }

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(obj), description: "Archive '\(obj.name)'")
        ]

        var payload: [String: JSONValue] = ["new_status": .string("archived")]
        if let reason { payload["reason"] = .string(reason) }

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .stateChange, actorId: ctx.userId,
                                        payload: .compact(payload))),
            description: "Record archive event"
        ))

        let reasonNote = reason.map { " (\($0))" } ?? ""
        return (steps, "Archive '\(obj.name)'\(reasonNote)")
    }

    // MARK: - Update Object

    private static func planUpdateObject(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }
        guard var obj = try await Store.shared.object(id: objectId) else {
            throw AgentPlanError.objectNotFound(objectId)
        }

        var changes: [String] = []
        if let name = intent.params.string("name") { obj.name = name; changes.append("name → \(name)") }
        if let cat = intent.params.string("category_name") { obj.categoryName = cat; changes.append("category → \(cat)") }
        if let notes = intent.params.string("notes") { obj.notes = notes; changes.append("notes updated") }
        if let sn = intent.params.string("serial_number") { obj.serialNumber = sn; changes.append("serial → \(sn)") }
        if let price = intent.params.double("purchase_price") { obj.purchasePrice = price; changes.append("price → \(price)") }
        if let p = intent.params.string("priority") { obj.priority = p; changes.append("priority → \(p)") }
        if let desc = intent.params.string("description") { obj.taskDescription = desc; changes.append("description updated") }
        if let due = intent.params.date("due_date") { obj.dueDate = due; changes.append("due date updated") }
        if let inst = intent.params.string("instructions") { obj.instructions = inst; changes.append("instructions updated") }

        guard !changes.isEmpty else { throw AgentPlanError.noChanges }

        let changeList = changes.joined(separator: ", ")

        var steps: [AgentStep] = [
            AgentStep(operation: .updateObject(obj), description: "Update '\(obj.name)': \(changeList)")
        ]

        steps.append(AgentStep(
            operation: .insertEvent(Evt(objectId: objectId, orgId: ctx.orgId,
                                        type: .updated, actorId: ctx.userId,
                                        payload: ["changes": .string(changeList)])),
            description: "Record update event"
        ))

        return (steps, "Update '\(obj.name)': \(changeList)")
    }

    // MARK: - Link

    private static func planLink(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) throws -> ([AgentStep], String) {
        guard let subjectId = intent.resolved["subject"]?.uuid else {
            throw AgentPlanError.unresolvedRef("subject")
        }
        guard let targetId = intent.resolved["target"]?.uuid else {
            throw AgentPlanError.unresolvedRef("target")
        }
        guard let predStr = intent.params.string("predicate"),
              let predicate = V2RelationshipType(rawValue: predStr) else {
            throw AgentPlanError.missingParam("predicate")
        }

        let subjectName = intent.resolved["subject"]?.displayName ?? "Object"
        let targetName = intent.resolved["target"]?.displayName ?? "Object"

        let edge = Edge(subjectId: subjectId, predicate: predicate,
                        targetId: targetId, orgId: ctx.orgId, createdBy: ctx.userId)

        let steps = [AgentStep(operation: .insertEdge(edge),
                               description: "Link '\(subjectName)' → \(predStr) → '\(targetName)'")]

        return (steps, "Link '\(subjectName)' \(predStr) '\(targetName)'")
    }

    // MARK: - Unlink

    private static func planUnlink(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) async throws -> ([AgentStep], String) {
        guard let subjectId = intent.resolved["subject"]?.uuid else {
            throw AgentPlanError.unresolvedRef("subject")
        }
        guard let targetId = intent.resolved["target"]?.uuid else {
            throw AgentPlanError.unresolvedRef("target")
        }
        guard let predStr = intent.params.string("predicate"),
              let predicate = V2RelationshipType(rawValue: predStr) else {
            throw AgentPlanError.missingParam("predicate")
        }

        let edges = try await Store.shared.edges(
            subjectId: subjectId, targetId: targetId,
            predicate: predicate, activeOnly: true
        )
        guard let edge = edges.first else { throw AgentPlanError.edgeNotFound }

        let subjectName = intent.resolved["subject"]?.displayName ?? "Object"
        let targetName = intent.resolved["target"]?.displayName ?? "Object"

        let steps = [AgentStep(operation: .closeEdge(edge.id),
                               description: "Remove '\(subjectName)' → \(predStr) → '\(targetName)'")]

        return (steps, "Unlink '\(subjectName)' \(predStr) '\(targetName)'")
    }

    // MARK: - Record Location

    private static func planRecordLocation(
        _ intent: ResolvedIntent,
        _ ctx: AgentContext
    ) throws -> ([AgentStep], String) {
        guard let objectId = intent.resolved["object"]?.uuid else {
            throw AgentPlanError.unresolvedRef("object")
        }

        let objectName = intent.resolved["object"]?.displayName ?? "Object"
        let lat = intent.params.double("latitude") ?? ctx.deviceLocation?.latitude
        let lng = intent.params.double("longitude") ?? ctx.deviceLocation?.longitude
        let label = intent.params.string("label") ?? ctx.deviceLocation?.label

        let loc = Loc(
            objectId: objectId, orgId: ctx.orgId,
            lat: lat, lng: lng, label: label,
            source: .manual, recordedBy: ctx.userId
        )

        let steps = [AgentStep(operation: .insertLocation(loc),
                               description: "Record location for '\(objectName)'")]
        let locDesc = label ?? (lat.map { "\($0), \(lng ?? 0)" } ?? "current position")
        return (steps, "Record '\(objectName)' at \(locDesc)")
    }

    // MARK: - Helpers

    private static func appendLocationStep(
        objectId: UUID,
        ctx: AgentContext,
        steps: inout [AgentStep],
        label: String
    ) {
        guard let loc = ctx.deviceLocation else { return }
        steps.append(AgentStep(
            operation: .insertLocation(Loc(
                objectId: objectId, orgId: ctx.orgId,
                lat: loc.latitude, lng: loc.longitude, label: loc.label,
                source: .gps, recordedBy: ctx.userId
            )),
            description: "Record \(label)"
        ))
    }

    private static func appendChecklistStep(
        text: String,
        taskId: UUID,
        sortOrder: Int,
        assigneeId: UUID?,
        ctx: AgentContext,
        steps: inout [AgentStep]
    ) {
        let itemId = UUID()
        let item = Obj.checklistItem(
            id: itemId, text: text, orgId: ctx.orgId,
            sortOrder: sortOrder, assignedTo: assigneeId, createdBy: ctx.userId
        )
        steps.append(AgentStep(
            operation: .insertObject(item),
            description: "Add checklist: '\(text)'"
        ))
        steps.append(AgentStep(
            operation: .insertEdge(Edge(
                subjectId: itemId, predicate: .childOf,
                targetId: taskId, orgId: ctx.orgId, createdBy: ctx.userId
            )),
            description: "Link checklist to task"
        ))
    }
}
