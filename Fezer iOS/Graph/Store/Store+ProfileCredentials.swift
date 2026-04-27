import Foundation

extension Store {
    private var profileCredentialsDB: SupabaseService { .shared }

    /// Profile credentials live in the v2 graph as `attachment` objects.
    ///
    /// Supported shapes:
    /// - Preferred: `api.object.type = attachment`, `meta.owner_user_id = user`, `meta.document_kind = credential`.
    /// - Compatibility: attachment objects linked with `attached_to` where `target_id = user.id`.
    func profileCredentials(
        userId: UUID,
        orgScopeId: UUID? = nil,
        limit: Int = 80
    ) async throws -> [Obj] {
        var candidates: [Obj] = []
        var edgeBackedIds = Set<UUID>()

        if let viaEdges = try? await objectsVia(predicate: .attachedTo, targetId: userId, type: .attachment) {
            candidates.append(contentsOf: viaEdges)
            edgeBackedIds.formUnion(viaEdges.map(\.id))
        }

        for key in ["owner_user_id", "user_id", "subject_user_id"] {
            if let rows = try? await profileCredentialObjectsByMetaUser(key: key, userId: userId, orgScopeId: orgScopeId, limit: limit) {
                candidates.append(contentsOf: rows)
            }
        }

        var unique: [UUID: Obj] = [:]
        for obj in candidates where obj.type == V2ObjectType.attachment.rawValue {
            if let orgScopeId, obj.orgId != orgScopeId { continue }
            guard edgeBackedIds.contains(obj.id) || obj.isProfileCredentialAttachment(for: userId) else { continue }
            unique[obj.id] = obj
        }

        return unique.values
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit)
            .map { $0 }
    }

    @discardableResult
    func createProfileCredential(
        userId: UUID,
        orgId: UUID,
        title: String,
        filePath: String,
        fileName: String,
        fileType: String,
        fileSize: Int,
        createdBy: UUID
    ) async throws -> Obj {
        let obj = Obj(
            id: UUID(),
            orgId: orgId,
            type: .attachment,
            name: title,
            status: .active,
            meta: [String: JSONValue].compact([
                "owner_user_id": .from(userId),
                "user_id": .from(userId),
                "document_kind": .string("credential"),
                "storage_bucket": .string("credentials"),
                "file_path": .from(filePath),
                "file_name": .from(fileName),
                "file_type": .from(fileType),
                "file_size": .from(fileSize),
            ]),
            createdBy: createdBy
        )

        try await insert(obj)

        let edge = Edge(
            subjectId: obj.id,
            predicate: .attachedTo,
            targetId: userId,
            orgId: orgId,
            createdBy: createdBy,
            meta: ["document_kind": .string("credential")]
        )
        try? await insert(edge)

        return obj
    }

    private func profileCredentialObjectsByMetaUser(
        key: String,
        userId: UUID,
        orgScopeId: UUID?,
        limit: Int
    ) async throws -> [Obj] {
        var query = profileCredentialsDB.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.attachment.rawValue)
            .eq("meta->>\(key)", value: userId.uuidString)
            .neq("status", value: V2ObjectStatus.archived.rawValue)

        if let orgScopeId {
            query = query.eq("org_id", value: orgScopeId.uuidString)
        }

        let data = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data

        return try DB.decoder.decode([Obj].self, from: data)
    }
}

private extension ObjectRecord {
    func isProfileCredentialAttachment(for userId: UUID) -> Bool {
        guard type == V2ObjectType.attachment.rawValue else { return false }

        let ownerMatches = meta.uuid("owner_user_id") == userId
            || meta.uuid("user_id") == userId
            || meta.uuid("subject_user_id") == userId

        let marker = (
            meta.string("document_kind")
            ?? meta.string("kind")
            ?? meta.string("purpose")
            ?? meta.string("profile_document_type")
            ?? meta.string("category")
        )?.lowercased()

        let bucket = meta.string("storage_bucket")?.lowercased()
        let path = meta.string("file_path")?.lowercased()

        return ownerMatches && (
            marker == "credential"
            || marker == "credentials"
            || bucket == "credentials"
            || path?.hasPrefix("credentials/") == true
            || path?.hasPrefix("users/") == true
        )
    }
}
