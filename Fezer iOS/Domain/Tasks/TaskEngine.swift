import Foundation

enum TaskEngine {

    static func statistics(
        createdBy: UUID? = nil,
        projectId: UUID? = nil
    ) async throws -> TaskStats {
        let store = Store.shared
        var tasks = try await store.objects(type: .task, excludeArchived: true, limit: 2000)

        if let pid = projectId {
            tasks = tasks.filter { $0.projectId == pid }
        }
        if let uid = createdBy {
            tasks = tasks.filter { $0.createdBy == uid }
        }

        let now = Date()
        var active = 0, upcoming = 0, completed = 0, onHold = 0, overdue = 0, urgent = 0
        var estHours = 0.0, actHours = 0.0

        for t in tasks {
            let s = V2ObjectStatus(rawValue: t.status)
            switch s {
            case .active:    active += 1
            case .upcoming:  upcoming += 1
            case .completed: completed += 1
            case .onHold:    onHold += 1
            case .pendingCompletionReview: active += 1
            default:         break
            }
            if let due = t.dueDate, due < now, s != .completed, s != .cancelled, s != .archived {
                overdue += 1
            }
            let p = t.priority ?? ""
            if p == "urgent" || p == "extreme", s != .completed, s != .cancelled {
                urgent += 1
            }
            estHours += t.estimatedHours ?? 0
            actHours += t.actualHours ?? 0
        }

        return TaskStats(
            total: tasks.count,
            active: active,
            upcoming: upcoming,
            completed: completed,
            onHold: onHold,
            overdue: overdue,
            urgent: urgent,
            estimatedHours: estHours,
            actualHours: actHours
        )
    }

    @discardableResult
    static func createPinTask(
        title: String,
        orgId: UUID,
        projectId: UUID,
        annotationX: Double,
        annotationY: Double,
        layerId: UUID?,
        priority: FezerTaskPriority,
        description: String?,
        assignedTo: UUID?,
        dueDate: Date?,
        by actorId: UUID
    ) async throws -> Obj {
        let store = Store.shared
        var task = try await store.createTask(
            title: title,
            orgId: orgId,
            description: description,
            priority: priority,
            status: .upcoming,
            assignedTo: assignedTo,
            projectId: projectId,
            dueDate: dueDate,
            createdBy: actorId
        )
        task.annotationX = annotationX
        task.annotationY = annotationY
        task.layerId = layerId
        try await store.update(task)
        if let fresh = try await store.object(id: task.id) { return fresh }
        return task
    }
}
