import Foundation

extension Store {

    private var db: SupabaseService { .shared }

    func contacts(orgId: UUID, limit: Int = 500) async throws -> [Obj] {
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("org_id", value: orgId.uuidString)
            .eq("type", value: V2ObjectType.contact.rawValue)
            .neq("status", value: V2ObjectStatus.archived.rawValue)
            .order("name")
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([Obj].self, from: data)
    }

    func contactsForProject(_ projectId: UUID) async throws -> [Obj] {
        try await objectsVia(predicate: .assignedToProject, targetId: projectId, type: .contact)
    }

    @discardableResult
    func createContact(
        name: String,
        orgId: UUID,
        phone: String? = nil,
        email: String? = nil,
        role: String? = nil,
        companyName: String? = nil,
        notes: String? = nil,
        isClient: Bool = false,
        createdBy: UUID? = nil
    ) async throws -> Obj {
        let obj = Obj(
            id: UUID(), orgId: orgId, type: .contact, name: name,
            meta: [String: JSONValue].compact([
                "phone": .from(phone),
                "email": .from(email),
                "role": .from(role),
                "company_name": .from(companyName),
                "notes": .from(notes),
                "is_client": isClient ? .bool(true) : .null,
            ]),
            createdBy: createdBy
        )
        try await insert(obj)
        return obj
    }

    func archiveContact(_ contactId: UUID) async throws {
        guard var obj = try await object(id: contactId), obj.isContact else { return }
        obj.status = V2ObjectStatus.archived.rawValue
        obj.meta["archived_at"] = .from(Date())
        obj.updatedAt = .now
        try await update(obj)

        let projectEdges = try await edges(subjectId: contactId, predicate: .assignedToProject, activeOnly: true)
        for edge in projectEdges {
            try await close(edge.id)
        }
    }

    func linkContactToUser(_ contactId: UUID, userId: UUID) async throws {
        guard var obj = try await object(id: contactId), obj.isContact else { return }
        obj.linkedUserId = userId
        obj.updatedAt = .now
        try await update(obj)
    }

    func assignContactToProject(_ contactId: UUID, projectId: UUID, orgId: UUID, createdBy: UUID? = nil) async throws {
        let existing = try await edges(subjectId: contactId, predicate: .assignedToProject, activeOnly: true)
        guard !existing.contains(where: { $0.targetId == projectId }) else { return }

        let edge = Edge(
            subjectId: contactId,
            predicate: .assignedToProject,
            targetId: projectId,
            orgId: orgId,
            createdBy: createdBy
        )
        try await insert(edge)
    }

    func removeContactFromProject(_ contactId: UUID, projectId: UUID) async throws {
        let projectEdges = try await edges(subjectId: contactId, predicate: .assignedToProject, activeOnly: true)
        for edge in projectEdges where edge.targetId == projectId {
            try await close(edge.id)
        }
    }
}
