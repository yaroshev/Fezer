import Foundation

extension Store {

    private var db: SupabaseService { .shared }

    // MARK: - Task Queries

    func visibleTasks(
        userId: UUID,
        includeCompleted: Bool = false,
        limit: Int = 500
    ) async throws -> [Obj] {
        var query = db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.task.rawValue)
            .neq("status", value: V2ObjectStatus.archived.rawValue)
            .or("created_by.eq.\(userId.uuidString),meta->>assigned_to.eq.\(userId.uuidString)")

        if !includeCompleted {
            query = query.neq("status", value: V2ObjectStatus.completed.rawValue)
        }

        let data = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        var base = try DB.decoder.decode([Obj].self, from: data)
        base = try await mergeGrantedAccessTasks(
            base: base,
            userId: userId,
            includeCompleted: includeCompleted,
            limit: limit,
            includeIf: { obj in
                if includeCompleted { return true }
                return obj.status != V2ObjectStatus.completed.rawValue
            }
        )
        base.sort { $0.createdAt > $1.createdAt }
        if base.count > limit {
            return Array(base.prefix(limit))
        }
        return base
    }

    /// Tasks where this user is the assignee (`meta.assigned_to`) in the given org — not "created by" or collaborator-only access.
    func tasksAssignedToUser(
        userId: UUID,
        orgId: UUID,
        includeCompleted: Bool = true,
        limit: Int = 500
    ) async throws -> [Obj] {
        var query = db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.task.rawValue)
            .eq("org_id", value: orgId.uuidString)
            .eq("meta->>assigned_to", value: userId.uuidString)
            .neq("status", value: V2ObjectStatus.archived.rawValue)

        if !includeCompleted {
            query = query.neq("status", value: V2ObjectStatus.completed.rawValue)
        }

        let data = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([Obj].self, from: data)
    }

    /// Projects this user touches via assigned tasks in the org (distinct project objects).
    func projectsForUserFromAssignedTasks(userId: UUID, orgId: UUID) async throws -> [Obj] {
        let tasks = try await tasksAssignedToUser(
            userId: userId,
            orgId: orgId,
            includeCompleted: true,
            limit: 500
        )
        var seen = Set<UUID>()
        var projects: [Obj] = []
        for t in tasks {
            guard let pid = t.projectId, seen.insert(pid).inserted else { continue }
            if let p = try await object(id: pid), p.isProject { projects.append(p) }
        }
        return projects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Tasks on a project assigned to a given user.
    func tasksForProjectAssignedToUser(projectId: UUID, userId: UUID, limit: Int = 500) async throws -> [Obj] {
        let tasks = try await objectsForProject(projectId, type: .task, limit: limit)
        return tasks.filter { $0.assignedTo == userId }
    }

    /// Tasks shared with the user (`relationship`: subject = user, predicate = `granted_access`, target = task) are not returned by the created/assigned object query; merge them here.
    /// Prefer `api.tasks_shared_with_me` (security definer) so RLS cannot hide grants or task rows; fall back to edge + `object(id:)` if the RPC is missing.
    private func mergeGrantedAccessTasks(
        base: [Obj],
        userId: UUID,
        includeCompleted: Bool,
        limit: Int,
        includeIf: (Obj) -> Bool
    ) async throws -> [Obj] {
        let shared: [Obj]
        do {
            struct Params: Encodable {
                let p_include_completed: Bool
                let p_limit: Int
            }
            struct RPCWrap: Decodable {
                let tasks_shared_with_me: [Obj]
            }
            let data = try await db.supabaseClient.schema("api")
                .rpc("tasks_shared_with_me", params: Params(p_include_completed: includeCompleted, p_limit: limit))
                .execute()
                .data
            let decoded: [Obj]
            if let rows = try? DB.decoder.decode([Obj].self, from: data) {
                decoded = rows
            } else if let w = try? DB.decoder.decode(RPCWrap.self, from: data) {
                decoded = w.tasks_shared_with_me
            } else {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "tasks_shared_with_me RPC"))
            }
            shared = decoded.filter(includeIf)
        } catch {
            shared = try await sharedTasksViaGrantedAccessEdges(userId: userId, includeIf: includeIf)
        }

        var seen = Set(base.map(\.id))
        var merged = base
        for obj in shared where !seen.contains(obj.id) {
            merged.append(obj)
            seen.insert(obj.id)
        }
        return merged
    }

    private func sharedTasksViaGrantedAccessEdges(userId: UUID, includeIf: (Obj) -> Bool) async throws -> [Obj] {
        let grantEdges = try await edges(subjectId: userId, predicate: .grantedAccess, activeOnly: true)
        var out: [Obj] = []
        for edge in grantEdges {
            let tid = edge.targetId
            guard let obj = try await object(id: tid),
                  obj.type == V2ObjectType.task.rawValue,
                  obj.status != V2ObjectStatus.archived.rawValue else { continue }
            guard includeIf(obj) else { continue }
            out.append(obj)
        }
        return out
    }

    /// Same as `visibleTasks`, then merges any listed ids by direct `object(id:)` fetch if missing from the list (list queries can briefly lag after insert).
    func visibleTasksEnsuring(
        userId: UUID,
        includeCompleted: Bool = false,
        ensuringObjectIds: [UUID] = [],
        limit: Int = 500
    ) async throws -> [Obj] {
        var list = try await visibleTasks(userId: userId, includeCompleted: includeCompleted, limit: limit)
        let have = Set(list.map(\.id))
        for id in ensuringObjectIds where !have.contains(id) {
            if let o = try await object(id: id), o.type == V2ObjectType.task.rawValue {
                list.insert(o, at: 0)
            }
        }
        return list
    }

    func overdueTasks(limit: Int = 200, mergeSharedWithUserId userId: UUID? = nil) async throws -> [Obj] {
        let now = Formatters.iso8601.string(from: Date())
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.task.rawValue)
            .not("status", operator: .in, value: "(completed,archived,cancelled)")
            .lt("meta->>due_date", value: now)
            .order("meta->>due_date", ascending: true)
            .limit(limit)
            .execute()
            .data
        var result = try DB.decoder.decode([Obj].self, from: data)
        if let uid = userId {
            result = try await mergeGrantedAccessTasks(
                base: result,
                userId: uid,
                includeCompleted: false,
                limit: limit,
                includeIf: { obj in
                    Self.isTaskOverdue(obj)
                }
            )
            result.sort { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
            if result.count > limit {
                result = Array(result.prefix(limit))
            }
        }
        return result
    }

    func urgentTasks(limit: Int = 200, mergeSharedWithUserId userId: UUID? = nil) async throws -> [Obj] {
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.task.rawValue)
            .not("status", operator: .in, value: "(completed,archived,cancelled)")
            .or("meta->>priority.eq.urgent,meta->>priority.eq.extreme")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        var result = try DB.decoder.decode([Obj].self, from: data)
        if let uid = userId {
            result = try await mergeGrantedAccessTasks(
                base: result,
                userId: uid,
                includeCompleted: false,
                limit: limit,
                includeIf: { obj in
                    Self.isTaskUrgentOpen(obj)
                }
            )
            result.sort { $0.createdAt > $1.createdAt }
            if result.count > limit {
                result = Array(result.prefix(limit))
            }
        }
        return result
    }

    private static func isTaskOverdue(_ obj: Obj) -> Bool {
        let terminal: Set<String> = [
            V2ObjectStatus.completed.rawValue,
            V2ObjectStatus.archived.rawValue,
            V2ObjectStatus.cancelled.rawValue,
        ]
        guard !terminal.contains(obj.status) else { return false }
        guard let due = obj.dueDate else { return false }
        return due < Date()
    }

    private static func isTaskUrgentOpen(_ obj: Obj) -> Bool {
        let terminal: Set<String> = [
            V2ObjectStatus.completed.rawValue,
            V2ObjectStatus.archived.rawValue,
            V2ObjectStatus.cancelled.rawValue,
        ]
        guard !terminal.contains(obj.status) else { return false }
        let p = obj.priority ?? ""
        return p == "urgent" || p == "extreme"
    }

    /// Tasks on this project attributed to a team: `assigned_to_team` (task → team) and/or `meta.team_id`.
    func tasksForProjectAssignedToTeam(projectId: UUID, teamId: UUID, limit: Int = 500) async throws -> [Obj] {
        var ids = Set<UUID>()
        let viaEdges = try await objectsVia(predicate: .assignedToTeam, targetId: teamId, type: .task)
        for o in viaEdges where o.projectId == projectId { ids.insert(o.id) }

        let projectTasks = try await objectsForProject(projectId, type: .task, limit: limit)
        for o in projectTasks where o.teamId == teamId { ids.insert(o.id) }

        return projectTasks
            .filter { ids.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func childTasks(parentId: UUID, includeCompleted: Bool = false) async throws -> [Obj] {
        var query = db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.task.rawValue)
            .eq("meta->>parent_task_id", value: parentId.uuidString)
            .neq("status", value: V2ObjectStatus.archived.rawValue)

        if !includeCompleted {
            query = query.neq("status", value: V2ObjectStatus.completed.rawValue)
        }

        let data = try await query
            .order("created_at", ascending: true)
            .execute()
            .data
        return try DB.decoder.decode([Obj].self, from: data)
    }

    // MARK: - Task CRUD

    @discardableResult
    func createTask(
        title: String,
        orgId: UUID,
        description: String? = nil,
        priority: FezerTaskPriority = .medium,
        status: V2ObjectStatus = .upcoming,
        assignedTo: UUID? = nil,
        projectId: UUID? = nil,
        categoryId: UUID? = nil,
        parentTaskId: UUID? = nil,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        locationId: UUID? = nil,
        estimatedHours: Double? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        instructions: String? = nil,
        dependencies: String? = nil,
        assigneeCanEdit: Bool = false,
        assigneeCanComplete: Bool = true,
        assigneeCanLeave: Bool = false,
        assigneeCanInvite: Bool = false,
        createdBy: UUID
    ) async throws -> Obj {
        var task = Obj.task(
            title: title, orgId: orgId,
            description: description,
            priority: priority.rawValue,
            status: status,
            assignedTo: assignedTo,
            projectId: projectId,
            categoryId: categoryId,
            parentTaskId: parentTaskId,
            locationId: locationId,
            startDate: startDate,
            dueDate: dueDate,
            estimatedHours: estimatedHours,
            safetyRequirements: safetyRequirements,
            materialsNeeded: materialsNeeded,
            instructions: instructions,
            dependencies: dependencies,
            assigneeCanEdit: assigneeCanEdit,
            assigneeCanComplete: assigneeCanComplete,
            assigneeCanLeave: assigneeCanLeave,
            assigneeCanInvite: assigneeCanInvite,
            createdBy: createdBy
        )

        if let uid = assignedTo {
            let assigneeUser = try? await lookupUser(uid)
            task.assignedFullName = assigneeUser?.displayName
        }

        var schedulePath: String?
        var scheduleName: String?
        var scheduleCode: String?
        if let lid = locationId,
           let site = try? await object(id: lid),
           site.type == V2ObjectType.site.rawValue {
            scheduleCode = site.code
            scheduleName = site.name
            if let c = site.code?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty {
                schedulePath = "\(c) — \(site.name)"
            } else {
                schedulePath = site.name
            }
            task.locationName = scheduleName
            task.locationPath = schedulePath
            task.locationCode = site.code
            task.locationTypeName = site.locationType
        }

        try await insert(task)

        let evt = Evt(
            objectId: task.id, orgId: orgId, type: .created,
            actorId: createdBy, payload: ["title": .string(title)]
        )
        try await insert(evt)

        if let lid = locationId {
            try await syncTaskScheduleSiteLocation(
                taskId: task.id,
                orgId: orgId,
                siteId: lid,
                locationPath: schedulePath,
                locationName: scheduleName,
                locationCode: scheduleCode,
                recordedBy: createdBy
            )
        }

        if let uid = assignedTo, uid != createdBy {
            _ = try? await shareTask(
                taskId: task.id,
                with: uid,
                by: createdBy,
                suppressNotification: true,
                recordAddedToTaskHistory: false
            )

            let creatorUser = try? await lookupUser(createdBy)
            let creatorName = creatorUser?.displayName ?? "Someone"
            await sendTaskNotification(
                to: uid,
                type: .taskAssigned,
                title: "Task Assigned",
                message: "\(creatorName) assigned you to: \(task.name)",
                taskId: task.id,
                taskName: task.name
            )
        }

        return task
    }

    func deleteTask(_ id: UUID) async throws {
        let children = try await childTasks(parentId: id, includeCompleted: true)
        for child in children {
            try await deleteTask(child.id)
        }

        let checklist = try await checklists(taskId: id)
        for item in checklist {
            try await delete(objectId: item.id)
        }

        let attachments = try await taskAttachments(taskId: id)
        for att in attachments {
            try await delete(objectId: att.id)
        }

        let inventoryAllocations = try await edges(targetId: id, predicate: .allocatedToTask, activeOnly: true)
        for edge in inventoryAllocations {
            try await close(edge.id)
        }

        try await delete(objectId: id)
    }

    // MARK: - Task ↔ inventory (tools / supplies)

    /// Objects linked to the task via `allocated_to_task` (planning — not physical location).
    func taskInventoryAllocations(taskId: UUID) async throws -> [Obj] {
        try await objectsVia(predicate: .allocatedToTask, targetId: taskId, type: nil)
    }

    /// Active allocation edges (subject = tool/supply, target = task).
    func taskInventoryAllocationEdges(taskId: UUID) async throws -> [Edge] {
        try await edges(targetId: taskId, predicate: .allocatedToTask, activeOnly: true)
    }

    @discardableResult
    func addTaskInventoryAllocation(objectId: UUID, taskId: UUID, by actorId: UUID) async throws -> Edge {
        guard let task = try await object(id: taskId), task.isTask else {
            throw TaskError.invalidData
        }
        guard let obj = try await object(id: objectId), obj.isTool || obj.isSupply else {
            throw TaskError.invalidData
        }
        guard obj.orgId == task.orgId else {
            throw TaskError.inventoryAllocationConflict("That item belongs to a different organization than this task.")
        }

        let existingSame = try await edges(
            subjectId: objectId, targetId: taskId, predicate: .allocatedToTask, activeOnly: true
        )
        if let edge = existingSame.first { return edge }

        if obj.isTool {
            let otherTasks = try await edges(subjectId: objectId, predicate: .allocatedToTask, activeOnly: true)
            if !otherTasks.isEmpty {
                throw TaskError.inventoryAllocationConflict(
                    "This tool is already linked to another task. Remove it there first."
                )
            }
        }

        let edge = Edge(
            subjectId: objectId,
            predicate: .allocatedToTask,
            targetId: taskId,
            orgId: task.orgId,
            createdBy: actorId
        )
        try await insert(edge)
        return edge
    }

    func removeTaskInventoryAllocation(edgeId: UUID) async throws {
        try await close(edgeId)
    }

    func assignTask(_ id: UUID, to userId: UUID, by actorId: UUID) async throws {
        guard var task = try await object(id: id) else { return }
        let previous = task.assignedTo
        task.assignedTo = userId

        let assigneeUser = try? await lookupUser(userId)
        task.assignedFullName = assigneeUser?.displayName

        if task.status == V2ObjectStatus.upcoming.rawValue {
            task.status = V2ObjectStatus.active.rawValue
        }
        task.updatedAt = .now
        try await update(task)

        let evt = Evt(
            objectId: id, orgId: task.orgId, type: .assignment,
            actorId: actorId, payload: [
                "assigned_to": .string(userId.uuidString),
                "previous": .from(previous),
            ].compact
        )
        try await insert(evt)

        let existingEdges = try await edges(targetId: id, predicate: .grantedAccess, activeOnly: true)
        let alreadyCollaborator = existingEdges.contains { $0.subjectId == userId }
        if !alreadyCollaborator {
            _ = try await shareTask(
                taskId: id,
                with: userId,
                by: actorId,
                suppressNotification: true,
                recordAddedToTaskHistory: false
            )
        }

        if userId != actorId {
            let actorUser = try? await lookupUser(actorId)
            let actorName = actorUser?.displayName ?? "Someone"
            await sendTaskNotification(
                to: userId,
                type: .taskAssigned,
                title: "Task Assigned",
                message: "\(actorName) assigned you to: \(task.name)",
                taskId: id,
                taskName: task.name
            )
        }
    }

    func completeTask(_ id: UUID, by actorId: UUID, hoursLogged: Double? = nil) async throws {
        guard var task = try await object(id: id) else { return }
        if let creator = task.createdBy, creator != actorId {
            try await submitTaskCompletionForCreatorReview(
                &task,
                taskId: id,
                actorId: actorId,
                hoursLogged: hoursLogged
            )
            return
        }
        try await finalizeTaskCompletion(&task, taskId: id, completedBy: actorId, hoursLogged: hoursLogged)
    }

    /// Creator confirms a task that was marked complete by someone else (`pending_completion_review` → `completed`).
    func confirmTaskCompletionByCreator(_ id: UUID, by actorId: UUID, hoursLogged: Double? = nil) async throws {
        guard var task = try await object(id: id) else { return }
        guard task.createdBy == actorId else { throw TaskError.unauthorized }
        guard task.status == V2ObjectStatus.pendingCompletionReview.rawValue else { return }
        task.completionReviewRequestedBy = nil
        try await finalizeTaskCompletion(&task, taskId: id, completedBy: actorId, hoursLogged: hoursLogged)
    }

    /// Creator sends the task back to active work when a completion request should not count as done yet.
    func rejectTaskCompletionReview(_ id: UUID, by actorId: UUID) async throws {
        guard var task = try await object(id: id) else { return }
        guard task.createdBy == actorId else { throw TaskError.unauthorized }
        guard task.status == V2ObjectStatus.pendingCompletionReview.rawValue else { return }
        let old = task.status
        let closer = task.completionReviewRequestedBy ?? task.assignedTo
        task.status = V2ObjectStatus.active.rawValue
        task.completionReviewRequestedBy = nil
        task.completedAt = nil
        task.updatedAt = .now
        try await update(task)
        let evt = Evt(
            objectId: id, orgId: task.orgId, type: .statusChange,
            actorId: actorId, payload: [
                "old_value": .string(old),
                "new_value": .string(V2ObjectStatus.active.rawValue),
                "completion_review_rejected": .bool(true),
            ]
        )
        try await insert(evt)

        if let closer {
            await MainActor.run {
                GamificationManager.shared.recordTaskCompletionRejected(taskId: id, closerUserId: closer)
            }
        }
    }

    private func submitTaskCompletionForCreatorReview(
        _ task: inout Obj,
        taskId: UUID,
        actorId: UUID,
        hoursLogged: Double?
    ) async throws {
        if task.status == V2ObjectStatus.pendingCompletionReview.rawValue { return }
        let old = task.status
        task.status = V2ObjectStatus.pendingCompletionReview.rawValue
        task.completionReviewRequestedBy = actorId
        task.completedAt = nil
        if let h = hoursLogged { task.actualHours = h }
        task.updatedAt = .now
        try await update(task)

        let evt = Evt(
            objectId: taskId, orgId: task.orgId, type: .statusChange,
            actorId: actorId, payload: [
                "old_value": .string(old),
                "new_value": .string(V2ObjectStatus.pendingCompletionReview.rawValue),
                "pending_creator_completion_review": .bool(true),
                "hours_logged": .from(hoursLogged),
            ].compact
        )
        try await insert(evt)

        let taskTitle = task.name
        await MainActor.run {
            GamificationManager.shared.recordTaskSubmittedForApproval(taskId: taskId, taskTitle: taskTitle)
        }

        guard let creatorId = task.createdBy else { return }
        let actorUser = try? await lookupUser(actorId)
        let actorName = actorUser?.displayName ?? "Someone"
        await sendTaskNotification(
            to: creatorId,
            type: .taskCompletionReviewRequest,
            title: "Confirm task completion",
            message: "\(actorName) marked “\(taskTitle)” complete — review and confirm",
            taskId: taskId,
            taskName: taskTitle
        )
    }

    private func finalizeTaskCompletion(
        _ task: inout Obj,
        taskId: UUID,
        completedBy: UUID,
        hoursLogged: Double?
    ) async throws {
        let creatorId = task.createdBy
        let wasPendingReview = task.status == V2ObjectStatus.pendingCompletionReview.rawValue
        let assigneeId = task.assignedTo

        task.status = V2ObjectStatus.completed.rawValue
        task.completedAt = .now
        task.completionReviewRequestedBy = nil
        if let h = hoursLogged { task.actualHours = h }
        task.updatedAt = .now
        try await update(task)

        let evt = Evt(
            objectId: taskId, orgId: task.orgId, type: .completion,
            actorId: completedBy, payload: [
                "hours_logged": .from(hoursLogged),
            ].compact
        )
        try await insert(evt)

        let proof = await taskCompletionProofState(taskId: taskId)
        let title = task.name
        let estimatedHours = task.estimatedHours

        // Decide which XP path to take. Three cases:
        //   1) Creator confirmed someone else's submission → full creator-verified bonus to closer.
        //   2) Creator closed their own task → self-completion (lower weight).
        //   3) Assignee/closer == creator path that didn't go through review → self-completion.
        if wasPendingReview, let creator = creatorId, creator == completedBy, let closer = assigneeId, closer != creator {
            await MainActor.run {
                GamificationManager.shared.recordTaskCompletionApproved(
                    taskId: taskId,
                    closerUserId: closer,
                    taskTitle: title,
                    estimatedHours: estimatedHours,
                    hasPhotoProof: proof.hasPhoto,
                    hasComment: proof.hasComment
                )
            }
        } else {
            await MainActor.run {
                GamificationManager.shared.recordTaskCompletedSelf(
                    taskId: taskId,
                    taskTitle: title,
                    estimatedHours: estimatedHours,
                    hasPhotoProof: proof.hasPhoto,
                    hasComment: proof.hasComment
                )
            }
        }
    }

    /// Inspects events on a task to determine whether the completion has photo proof and a
    /// comment. Cheap query — only called once on completion.
    private func taskCompletionProofState(taskId: UUID) async -> (hasPhoto: Bool, hasComment: Bool) {
        do {
            let recent = try await events(objectId: taskId, type: nil, limit: 30, offset: 0)
            var hasPhoto = false
            var hasComment = false
            for evt in recent {
                if !hasPhoto, let url = evt.payload.string("photo_url"), !url.isEmpty {
                    hasPhoto = true
                }
                if !hasComment, evt.type == EventRecord.comment,
                   let text = evt.payload.string("content"),
                   text.trimmingCharacters(in: .whitespaces).count >= 12 {
                    hasComment = true
                }
                if hasPhoto && hasComment { break }
            }
            return (hasPhoto, hasComment)
        } catch {
            return (false, false)
        }
    }

    func unassignTask(_ id: UUID, by actorId: UUID) async throws {
        guard var task = try await object(id: id) else { return }
        let previous = task.assignedTo
        task.assignedTo = nil
        task.assignedFullName = nil
        task.status = V2ObjectStatus.upcoming.rawValue
        task.updatedAt = .now
        try await update(task)

        let evt = Evt(
            objectId: id, orgId: task.orgId, type: .assignment,
            actorId: actorId, payload: [
                "unassigned": .bool(true),
                "previous": .from(previous),
            ].compact
        )
        try await insert(evt)
    }

    func setTaskStatus(_ id: UUID, status: V2ObjectStatus, by actorId: UUID) async throws {
        guard var task = try await object(id: id) else { return }
        let old = task.status
        task.status = status.rawValue
        if status == .completed { task.completedAt = .now }
        task.updatedAt = .now
        try await update(task)

        let evt = Evt(
            objectId: id, orgId: task.orgId, type: .statusChange,
            actorId: actorId, payload: [
                "old_value": .string(old),
                "new_value": .string(status.rawValue),
            ]
        )
        try await insert(evt)
    }

    func setTaskProgress(
        _ taskId: UUID,
        percent: Double,
        estimatedHours: Double?,
        actualHours: Double?
    ) async throws {
        guard var task = try await object(id: taskId) else { return }
        task.progress = percent
        if let e = estimatedHours { task.estimatedHours = e }
        if let a = actualHours { task.actualHours = a }
        task.updatedAt = .now
        try await update(task)
    }

    // MARK: - Comments & Events

    @discardableResult
    func addTaskComment(
        taskId: UUID,
        text: String,
        by actorId: UUID,
        photoUrl: String? = nil,
        /// When set, marks this comment as a **work session start** (visible to the creator in Plan → Who).
        workSessionStartNumber: Int? = nil
    ) async throws -> Evt {
        guard let task = try await object(id: taskId) else {
            throw TaskError.invalidData
        }
        var payload: [String: JSONValue] = [
            "content": .string(text),
            "photo_url": .from(photoUrl),
        ]
        if let n = workSessionStartNumber {
            payload["work_session_start"] = .bool(true)
            payload["session_number"] = .number(Double(n))
        }
        let evt = Evt(
            objectId: taskId, orgId: task.orgId, type: .comment,
            actorId: actorId, payload: payload.compact
        )
        try await insert(evt)

        let isWorkSessionStart = workSessionStartNumber != nil
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let taskTitle = task.name
        let commentEventId = evt.id
        await MainActor.run {
            if let url = photoUrl, !url.isEmpty {
                GamificationManager.shared.recordProofAttached(taskId: taskId, photoUrl: url)
            }
            // Substantive standalone commentary (skip session-start markers + tiny notes).
            if !isWorkSessionStart, trimmed.count >= 12 {
                GamificationManager.shared.recordCommentary(taskId: taskId, eventId: commentEventId, taskTitle: taskTitle)
            }
        }
        return evt
    }

    func editTaskComment(eventId: UUID, newText: String) async throws {
        try await updateEventPayload(eventId: eventId, payload: ["content": .string(newText)])
    }

    func deleteTaskComment(eventId: UUID) async throws {
        try await db.supabaseClient.schema("api").from("event")
            .delete()
            .eq("id", value: eventId.uuidString)
            .execute()
    }

    func logWorkSession(
        taskId: UUID,
        hours: Double,
        by actorId: UUID,
        photoUrl: String?,
        comment: String?
    ) async throws {
        guard let task = try await object(id: taskId) else { return }
        let evt = Evt(
            objectId: taskId, orgId: task.orgId, type: .hoursLogged,
            actorId: actorId, payload: [
                "hours_logged": .number(hours),
                "content": .from(comment),
                "photo_url": .from(photoUrl),
                "update_type": .string("work_session"),
            ].compact
        )
        try await insert(evt)

        let title = task.name
        let evtId = evt.id
        let trimmedComment = comment?.trimmingCharacters(in: .whitespaces) ?? ""
        await MainActor.run {
            GamificationManager.shared.recordWorkSessionLogged(
                taskId: taskId,
                sessionId: evtId.uuidString,
                hours: hours,
                taskTitle: title
            )
            if let url = photoUrl, !url.isEmpty {
                GamificationManager.shared.recordProofAttached(taskId: taskId, photoUrl: url)
            }
            if trimmedComment.count >= 12 {
                GamificationManager.shared.recordCommentary(taskId: taskId, eventId: evtId, taskTitle: title)
            }
        }
    }

    // MARK: - Checklist Items

    @discardableResult
    func addChecklistItem(
        taskId: UUID,
        text: String,
        orgId: UUID,
        sortOrder: Int,
        by actorId: UUID
    ) async throws -> Obj {
        let item = Obj.checklistItem(
            text: text, orgId: orgId,
            sortOrder: sortOrder,
            createdBy: actorId
        )
        try await insert(item)
        let edge = Edge(
            subjectId: item.id, predicate: .childOf,
            targetId: taskId, orgId: orgId, createdBy: actorId
        )
        try await insert(edge)
        return item
    }

    func toggleChecklistItem(_ id: UUID, by actorId: UUID) async throws {
        guard var item = try await object(id: id) else { return }
        let wasCompleted = item.isCompleted
        item.isCompleted = !wasCompleted
        item.completedBy = wasCompleted ? nil : actorId
        item.completedAt = wasCompleted ? nil : .now
        item.updatedAt = .now
        try await update(item)
    }

    func updateChecklistItemText(_ id: UUID, text: String) async throws {
        guard var item = try await object(id: id) else { return }
        item.name = text
        item.itemText = text
        item.updatedAt = .now
        try await update(item)
    }

    func deleteChecklistItem(_ id: UUID) async throws {
        let attachments = try await objectsVia(predicate: .attachedTo, targetId: id, type: .attachment)
        for att in attachments {
            try await delete(objectId: att.id)
        }
        try await delete(objectId: id)
    }

    func assignChecklistItem(_ id: UUID, to userId: UUID?) async throws {
        guard var item = try await object(id: id) else { return }
        item.assignedTo = userId
        item.updatedAt = .now
        try await update(item)
    }

    // MARK: - Task Attachments

    func taskAttachments(taskId: UUID) async throws -> [Obj] {
        struct Params: Encodable {
            let p_target_id: String
        }
        do {
            let data = try await db.supabaseClient.schema("api")
                .rpc("attachment_objects_for_target", params: Params(p_target_id: taskId.uuidString))
                .execute()
                .data
            let decoded: [Obj]
            if let rows = try? DB.decoder.decode([Obj].self, from: data) {
                decoded = rows
            } else {
                struct RPCWrap: Decodable {
                    let attachment_objects_for_target: [Obj]
                }
                decoded = try DB.decoder.decode(RPCWrap.self, from: data).attachment_objects_for_target
            }
            return decoded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch {
            return try await objectsVia(predicate: .attachedTo, targetId: taskId, type: .attachment)
        }
    }

    @discardableResult
    func addTaskAttachment(
        taskId: UUID,
        name: String,
        filePath: String,
        fileName: String,
        fileType: String,
        fileSize: Int,
        orgId: UUID,
        by actorId: UUID
    ) async throws -> Obj {
        let att = Obj.drawing(
            name: name, orgId: orgId,
            filePath: filePath, fileName: fileName,
            fileType: fileType, fileSize: fileSize,
            createdBy: actorId
        )
        var obj = att
        obj = ObjectRecord(
            id: att.id, orgId: orgId,
            type: V2ObjectType.attachment.rawValue,
            name: name, status: V2ObjectStatus.active.rawValue,
            meta: att.meta, createdBy: actorId
        )
        try await insert(obj)
        let edge = Edge(
            subjectId: obj.id, predicate: .attachedTo,
            targetId: taskId, orgId: orgId, createdBy: actorId
        )
        try await insert(edge)
        return obj
    }

    func deleteTaskAttachment(_ id: UUID) async throws {
        try await delete(objectId: id)
    }

    // MARK: - Collaborators

    func taskCollaborators(taskId: UUID) async throws -> [Edge] {
        try await edges(targetId: taskId, predicate: .grantedAccess, activeOnly: true)
    }

    func removeCollaborator(_ edgeId: UUID) async throws {
        try await close(edgeId)
    }

    @discardableResult
    func shareTask(
        taskId: UUID,
        with userId: UUID,
        by actorId: UUID,
        suppressNotification: Bool = false,
        /// Set `false` when `shareTask` is used as a side effect of assignee assignment (assignment event already records that).
        recordAddedToTaskHistory: Bool = true
    ) async throws -> Edge {
        guard let task = try await object(id: taskId) else {
            throw TaskError.invalidData
        }
        let edge = Edge(
            subjectId: userId, predicate: .grantedAccess,
            targetId: taskId, orgId: task.orgId, createdBy: actorId,
            meta: [
                "can_edit": .bool(false),
                "can_complete": .bool(true),
                "can_leave": .bool(true),
                "can_invite": .bool(false),
            ]
        )
        try await insert(edge)

        let actorUser = try? await lookupUser(actorId)
        let actorRaw = actorUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let actorName = actorRaw.isEmpty ? "Someone" : actorRaw
        let addedUser = try? await lookupUser(userId)
        let addedRaw = addedUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let addedName = addedRaw.isEmpty ? "Someone" : addedRaw

        if recordAddedToTaskHistory, userId != actorId {
            _ = try? await addTaskComment(
                taskId: taskId,
                text: "\(actorName) added \(addedName) to this task",
                by: actorId,
                photoUrl: nil
            )
        }

        if !suppressNotification, userId != actorId {
            await sendTaskNotification(
                to: userId,
                type: .taskAssigned,
                title: "Added to Task",
                message: "\(actorName) added you to: \(task.name)",
                taskId: taskId,
                taskName: task.name
            )
        }

        return edge
    }

    func updateCollaboratorPermissions(
        _ collaboratorId: UUID,
        canEdit: Bool,
        canComplete: Bool,
        canLeave: Bool,
        canInvite: Bool
    ) async throws {
        let updated: [String: JSONValue] = [
            "can_edit": .bool(canEdit),
            "can_complete": .bool(canComplete),
            "can_leave": .bool(canLeave),
            "can_invite": .bool(canInvite),
        ]
        try await updateEdgeMeta(collaboratorId, meta: updated)
    }

    /// Persists creator-only directions for a participant on the task object (`meta.participant_directions`).
    func saveTaskParticipantDirections(taskId: UUID, participantUserId: UUID, text: String?) async throws {
        guard var obj = try await object(id: taskId) else {
            throw TaskError.invalidData
        }
        obj.setParticipantDirections(for: participantUserId, text: text)
        obj.updatedAt = .now
        try await update(obj)
    }

    // MARK: - Task schedule location (WHERE on the task object)

    /// When the user sets or changes the task’s scheduled site (`meta.location_id`), append a v2 `api.location` row
    /// so map/current-location queries and collaborators see the same placement. Cleared schedule (`siteId == nil`) does not add rows (append-only history).
    func syncTaskScheduleSiteLocation(
        taskId: UUID,
        orgId: UUID,
        siteId: UUID?,
        locationPath: String?,
        locationName: String?,
        locationCode: String?,
        recordedBy: UUID?
    ) async throws {
        guard let siteId else { return }

        let trimmedPath = locationPath?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = locationName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCode = locationCode?.trimmingCharacters(in: .whitespacesAndNewlines)

        var label: String? = {
            if let p = trimmedPath, !p.isEmpty { return p }
            if let n = trimmedName, !n.isEmpty {
                if let c = trimmedCode, !c.isEmpty { return "\(c) — \(n)" }
                return n
            }
            return nil
        }()
        if label == nil, let site = try await object(id: siteId), site.type == V2ObjectType.site.rawValue {
            if let c = site.code, !c.isEmpty {
                label = "\(c) — \(site.name)"
            } else {
                label = site.name
            }
        }

        // Prefer the site object’s own `api.location` pin (GPS / surveyed) over blueprint geometry.
        var lat: Double?
        var lng: Double?
        if let sitePin = try await currentLocation(objectId: siteId) {
            lat = sitePin.lat
            lng = sitePin.lng
        }

        let loc = Loc(
            objectId: taskId,
            orgId: orgId,
            lat: lat,
            lng: lng,
            label: label,
            siteId: siteId,
            source: .site,
            recordedBy: recordedBy
        )
        try await insert(loc)

        if let actor = recordedBy {
            let evt = Evt(
                objectId: taskId,
                orgId: orgId,
                type: .locationRecorded,
                actorId: actor,
                payload: [
                    "location_site_id": .string(siteId.uuidString),
                    "location_label": .from(label),
                ].compact
            )
            try await insert(evt)
        }
    }

    // MARK: - Task Notifications

    private struct NotificationInsert: Encodable {
        let id: String
        let user_id: String
        let title: String
        let message: String
        let type: String
        let related_id: String
        let is_read: Bool
        let data: [String: String]
    }

    func sendTaskNotification(
        to userId: UUID,
        type: NotificationType,
        title: String,
        message: String,
        taskId: UUID,
        taskName: String
    ) async {
        let row = NotificationInsert(
            id: UUID().uuidString,
            user_id: userId.uuidString,
            title: title,
            message: message,
            type: type.rawValue,
            related_id: taskId.uuidString,
            is_read: false,
            data: ["task_id": taskId.uuidString, "task_name": taskName]
        )
        do {
            try await db.supabaseClient.schema("api")
                .from("notifications")
                .insert(row)
                .execute()
        } catch {
            debugLog("Store: failed to insert task notification: \(error)")
        }
    }

    // MARK: - Task participation requests

    private struct ParticipationNotificationRow: Decodable {
        let id: String
        let data: [String: String]?
    }

    /// Pending join requests for this task (creator inbox).
    func pendingTaskParticipationRequests(taskId: UUID, creatorUserId: UUID) async throws -> [(notificationId: UUID, requesterId: UUID)] {
        let response = try await db.supabaseClient.schema("api")
            .from("notifications")
            .select("id, data")
            .eq("user_id", value: creatorUserId.uuidString)
            .eq("type", value: NotificationType.taskParticipationRequest.rawValue)
            .eq("related_id", value: taskId.uuidString)
            .eq("is_read", value: false)
            .execute()
        let rows = try JSONDecoder().decode([ParticipationNotificationRow].self, from: response.data)
        var out: [(UUID, UUID)] = []
        for row in rows {
            guard let nid = UUID(uuidString: row.id),
                  let ridStr = row.data?["requester_id"],
                  let rid = UUID(uuidString: ridStr) else { continue }
            out.append((nid, rid))
        }
        return out
    }

    private func hasPendingParticipationRequest(taskId: UUID, requesterId: UUID, creatorUserId: UUID) async throws -> Bool {
        let pending = try await pendingTaskParticipationRequests(taskId: taskId, creatorUserId: creatorUserId)
        return pending.contains { $0.requesterId == requesterId }
    }

    /// Non-participant asks to join; notifies the task creator.
    func requestTaskParticipation(
        taskId: UUID,
        taskTitle: String,
        creatorId: UUID,
        requesterId: UUID,
        requesterDisplayName: String
    ) async throws {
        guard requesterId != creatorId else { return }
        if try await hasPendingParticipationRequest(taskId: taskId, requesterId: requesterId, creatorUserId: creatorId) {
            throw TaskError.duplicateParticipationRequest
        }
        let row = NotificationInsert(
            id: UUID().uuidString,
            user_id: creatorId.uuidString,
            title: "Task participation request",
            message: "\(requesterDisplayName) asked to join “\(taskTitle)”",
            type: NotificationType.taskParticipationRequest.rawValue,
            related_id: taskId.uuidString,
            is_read: false,
            data: [
                "task_id": taskId.uuidString,
                "task_name": taskTitle,
                "requester_id": requesterId.uuidString,
            ]
        )
        try await db.supabaseClient.schema("api")
            .from("notifications")
            .insert(row)
            .execute()
        NotificationCenter.default.post(name: NotificationNames.notificationsFeedChanged, object: nil)
    }

    func approveTaskParticipationRequest(
        notificationId: UUID,
        taskId: UUID,
        requesterId: UUID,
        creatorId: UUID
    ) async throws {
        try await shareTask(taskId: taskId, with: requesterId, by: creatorId, suppressNotification: false)
        try await markNotificationRead(id: notificationId)
    }

    func declineTaskParticipationRequest(notificationId: UUID) async throws {
        try await markNotificationRead(id: notificationId)
    }

    // MARK: - Task permission requests (participant → creator)

    enum TaskPermissionRequestKind: String, Sendable, CaseIterable {
        case canEditTaskDetails = "can_edit"
        case canLeaveTask = "can_leave"
        case canInviteParticipants = "can_invite"
    }

    /// Stable ordering for messages and `request_kinds` payload.
    private static let taskPermissionRequestKindOrder: [TaskPermissionRequestKind] = [
        .canEditTaskDetails, .canLeaveTask, .canInviteParticipants,
    ]

    /// Notifies the task creator that a participant wants one or more permission flags changed.
    func requestTaskPermissionChange(
        taskId: UUID,
        taskTitle: String,
        creatorId: UUID,
        requesterId: UUID,
        requesterDisplayName: String,
        kind: TaskPermissionRequestKind
    ) async throws {
        try await requestTaskPermissionChanges(
            taskId: taskId,
            taskTitle: taskTitle,
            creatorId: creatorId,
            requesterId: requesterId,
            requesterDisplayName: requesterDisplayName,
            kinds: [kind]
        )
    }

    func requestTaskPermissionChanges(
        taskId: UUID,
        taskTitle: String,
        creatorId: UUID,
        requesterId: UUID,
        requesterDisplayName: String,
        kinds: [TaskPermissionRequestKind]
    ) async throws {
        guard requesterId != creatorId else { return }
        let ordered = Self.taskPermissionRequestKindOrder.filter { kinds.contains($0) }
        guard !ordered.isEmpty else { return }

        let title = "Task permission request"
        let labels = ordered.map { Self.permissionRequestNotificationLabel($0) }
        let summary: String
        if labels.count == 1 {
            summary = labels[0]
        } else {
            let joined = labels.dropLast().joined(separator: ", ")
            summary = "\(joined), and \(labels.last!)"
        }
        let message = "\(requesterDisplayName) asked for \(summary) on “\(taskTitle)”"

        let joinedKinds = ordered.map(\.rawValue).joined(separator: ",")
        let primaryKind = ordered[0].rawValue

        let row = NotificationInsert(
            id: UUID().uuidString,
            user_id: creatorId.uuidString,
            title: title,
            message: message,
            type: NotificationType.taskPermissionChangeRequest.rawValue,
            related_id: taskId.uuidString,
            is_read: false,
            data: [
                "task_id": taskId.uuidString,
                "task_name": taskTitle,
                "requester_id": requesterId.uuidString,
                "request_kind": primaryKind,
                "request_kinds": joinedKinds,
            ]
        )
        try await db.supabaseClient.schema("api")
            .from("notifications")
            .insert(row)
            .execute()
        NotificationCenter.default.post(name: NotificationNames.notificationsFeedChanged, object: nil)
    }

    private static func permissionRequestNotificationLabel(_ k: TaskPermissionRequestKind) -> String {
        switch k {
        case .canEditTaskDetails: return "edit access"
        case .canLeaveTask: return "permission to leave"
        case .canInviteParticipants: return "permission to add people"
        }
    }

    private func markNotificationRead(id: UUID) async throws {
        let patch = NotificationUpdate(isRead: true)
        try await db.supabaseClient.schema("api")
            .from("notifications")
            .update(patch)
            .eq("id", value: id.uuidString)
            .execute()
        NotificationCenter.default.post(name: NotificationNames.notificationsFeedChanged, object: nil)
    }
}
