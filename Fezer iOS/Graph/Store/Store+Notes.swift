import Foundation

enum NoteError: LocalizedError {
    case invalidData
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidData: return "Invalid note data"
        case .unauthorized: return "You don’t have permission to change this note"
        }
    }
}

extension Store {

    private var db: SupabaseService { .shared }

    private func relationship(id: UUID) async throws -> Edge? {
        let data = try await db.supabaseClient.schema("api").from("relationship")
            .select(DB.edgeSelect)
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
            .data
        return try DB.decoder.decode([Edge].self, from: data).first
    }

    private func noteAccessEdge(noteId: UUID, userId: UUID) async throws -> Edge? {
        try await edges(
            subjectId: userId,
            targetId: noteId,
            predicate: .grantedAccess,
            activeOnly: true
        ).first
    }

    private func canEditNote(_ note: Obj, userId: UUID) async throws -> Bool {
        if note.createdBy == userId { return true }
        return try await noteAccessEdge(noteId: note.id, userId: userId)?.collaboratorCanEdit == true
    }

    private func canManageNoteSharing(_ note: Obj, userId: UUID) async throws -> Bool {
        if note.createdBy == userId { return true }
        return try await noteAccessEdge(noteId: note.id, userId: userId)?.collaboratorCanInvite == true
    }

    // MARK: - Query

    /// Notes created by the user in the active org, plus notes shared directly with them in that same umbrella.
    func visibleNotes(userId: UUID, orgId: UUID, limit: Int = 5000) async throws -> [Obj] {
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("org_id", value: orgId.uuidString)
            .eq("type", value: V2ObjectType.note.rawValue)
            .neq("status", value: V2ObjectStatus.archived.rawValue)
            .eq("created_by", value: userId.uuidString)
            .order("updated_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        var base = try DB.decoder.decode([Obj].self, from: data)
        let shared = try await sharedNotesViaGrantedAccess(userId: userId, orgId: orgId, limit: limit)
        var seen = Set(base.map(\.id))
        for o in shared where !seen.contains(o.id) {
            base.append(o)
            seen.insert(o.id)
        }
        base.sort { $0.updatedAt > $1.updatedAt }
        if base.count > limit { return Array(base.prefix(limit)) }
        return base
    }

    private func sharedNotesViaGrantedAccess(userId: UUID, orgId: UUID, limit: Int) async throws -> [Obj] {
        let grantEdges = try await edges(subjectId: userId, predicate: .grantedAccess, activeOnly: true)
        var out: [Obj] = []
        for edge in grantEdges {
            guard let obj = try await object(id: edge.targetId),
                  obj.isNote,
                  obj.orgId == orgId,
                  obj.status != V2ObjectStatus.archived.rawValue
            else { continue }
            out.append(obj)
            if out.count >= limit { break }
        }
        return out
    }

    // MARK: - CRUD

    @discardableResult
    func createNote(
        title: String,
        orgId: UUID,
        lines: [ScratchpadLine],
        createdBy: UUID
    ) async throws -> Obj {
        let note = Obj.note(title: title, orgId: orgId, lines: lines, createdBy: createdBy)
        try await insert(note)

        let evt = Evt(
            objectId: note.id, orgId: orgId, type: .created,
            actorId: createdBy, payload: ["title": .string(title)]
        )
        try await insert(evt)
        return note
    }

    func updateNoteContent(noteId: UUID, title: String, lines: [ScratchpadLine], by actorId: UUID) async throws {
        guard var note = try await object(id: noteId), note.isNote else {
            throw NoteError.invalidData
        }
        guard try await canEditNote(note, userId: actorId) else {
            throw NoteError.unauthorized
        }
        note.name = title
        note.noteLines = lines
        note.updatedAt = .now
        try await update(note)
    }

    func archiveNote(noteId: UUID) async throws {
        guard var note = try await object(id: noteId), note.isNote else {
            throw NoteError.invalidData
        }
        note.status = V2ObjectStatus.archived.rawValue
        note.updatedAt = .now
        try await update(note)
    }

    func deleteNote(noteId: UUID) async throws {
        guard var note = try await object(id: noteId), note.isNote else {
            throw NoteError.invalidData
        }
        // Archive instead of hard-deleting/closing grants first. Collaborators keep enough
        // visibility to receive the realtime update, then clients drop the page locally.
        note.status = V2ObjectStatus.archived.rawValue
        note.updatedAt = .now
        try await update(note)
    }

    // MARK: - Sharing

    func noteCollaborators(noteId: UUID) async throws -> [Edge] {
        try await edges(targetId: noteId, predicate: .grantedAccess, activeOnly: true)
    }

    @discardableResult
    func shareNote(
        noteId: UUID,
        with userId: UUID,
        by actorId: UUID,
        canEdit: Bool
    ) async throws -> Edge {
        guard let note = try await object(id: noteId), note.isNote else {
            throw NoteError.invalidData
        }
        guard userId != note.createdBy, userId != actorId else {
            throw NoteError.invalidData
        }
        guard try await canManageNoteSharing(note, userId: actorId) else {
            throw NoteError.unauthorized
        }
        let existing = try await noteCollaborators(noteId: noteId)
        if let e = existing.first(where: { $0.subjectId == userId }) {
            var m = e.meta
            m["can_edit"] = .bool(canEdit)
            m["can_complete"] = m["can_complete"] ?? .bool(false)
            m["can_leave"] = m["can_leave"] ?? .bool(true)
            m["can_invite"] = m["can_invite"] ?? .bool(false)
            try await updateEdgeMeta(e.id, meta: m)
            return (try await relationship(id: e.id)) ?? e
        }
        let edge = Edge(
            subjectId: userId,
            predicate: .grantedAccess,
            targetId: noteId,
            orgId: note.orgId,
            createdBy: actorId,
            meta: [
                "can_edit": .bool(canEdit),
                "can_complete": .bool(false),
                "can_leave": .bool(true),
                "can_invite": .bool(false),
            ]
        )
        try await insert(edge)
        return edge
    }

    func updateNoteCollaboratorPermission(edgeId: UUID, canEdit: Bool, by actorId: UUID) async throws {
        guard let e = try await relationship(id: edgeId) else { throw NoteError.invalidData }
        guard let note = try await object(id: e.targetId), note.isNote,
              try await canManageNoteSharing(note, userId: actorId)
        else { throw NoteError.unauthorized }
        var m = e.meta
        m["can_edit"] = .bool(canEdit)
        try await updateEdgeMeta(edgeId, meta: m)
    }

    func removeNoteCollaborator(edgeId: UUID, by actorId: UUID) async throws {
        guard let e = try await relationship(id: edgeId) else { throw NoteError.invalidData }
        guard let note = try await object(id: e.targetId), note.isNote,
              try await canManageNoteSharing(note, userId: actorId)
        else { throw NoteError.unauthorized }
        try await close(edgeId)
    }

    /// Stops a collaborator’s access to a note (same as the owner “removing” that person, or the collaborator leaving a note that was shared with them). Does not archive or delete the note object.
    func leaveSharedNote(userId: UUID, noteId: UUID) async throws {
        let list = try await edges(
            subjectId: userId, targetId: noteId, predicate: .grantedAccess, activeOnly: true
        )
        guard let edge = list.first else { throw NoteError.invalidData }
        try await close(edge.id)
    }

    // MARK: - Note → task

    /// Creates a home-screen task from a whole note. Non–to-do lines become description; to-do lines become checklist items when `convertTodosToChecklist` is true.
    @discardableResult
    func convertNoteToTask(
        noteId: UUID,
        orgId: UUID,
        projectId: UUID?,
        assignedTo: UUID?,
        convertTodosToChecklist: Bool,
        createdBy: UUID
    ) async throws -> Obj {
        guard let note = try await object(id: noteId), note.isNote, note.orgId == orgId else {
            throw NoteError.invalidData
        }
        let lines = note.noteLines
        let title = note.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let taskTitle: String
        if title.isEmpty {
            taskTitle = "Note"
        } else {
            taskTitle = title
        }

        let descParts = lines.compactMap { line -> String? in
            guard line.listStyle != .todo else { return nil }
            let t = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        let description = descParts.isEmpty ? nil : descParts.joined(separator: "\n")

        let task = try await createTask(
            title: taskTitle,
            orgId: orgId,
            description: description,
            priority: .medium,
            status: .upcoming,
            assignedTo: assignedTo,
            projectId: projectId,
            categoryId: nil,
            parentTaskId: nil,
            dueDate: nil,
            startDate: nil,
            locationId: nil,
            estimatedHours: nil,
            safetyRequirements: nil,
            materialsNeeded: nil,
            instructions: nil,
            dependencies: nil,
            assigneeCanEdit: false,
            assigneeCanComplete: true,
            assigneeCanLeave: false,
            assigneeCanInvite: false,
            createdBy: createdBy
        )

        if convertTodosToChecklist {
            let todos = lines.filter { $0.listStyle == .todo }
            for (i, line) in todos.enumerated() {
                let t = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                _ = try await addChecklistItem(
                    taskId: task.id,
                    text: t,
                    orgId: orgId,
                    sortOrder: i,
                    by: createdBy
                )
            }
        }
        return task
    }

    @discardableResult
    func convertLineToTask(
        line: ScratchpadLine,
        orgId: UUID,
        projectId: UUID?,
        assignedTo: UUID?,
        createdBy: UUID
    ) async throws -> Obj {
        let t = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = t.isEmpty ? "Task" : t
        return try await createTask(
            title: title,
            orgId: orgId,
            description: nil,
            priority: .medium,
            status: .upcoming,
            assignedTo: assignedTo,
            projectId: projectId,
            categoryId: nil,
            parentTaskId: nil,
            dueDate: nil,
            startDate: nil,
            locationId: nil,
            estimatedHours: nil,
            safetyRequirements: nil,
            materialsNeeded: nil,
            instructions: nil,
            dependencies: nil,
            assigneeCanEdit: false,
            assigneeCanComplete: true,
            assigneeCanLeave: false,
            assigneeCanInvite: false,
            createdBy: createdBy
        )
    }
}
