import Foundation

struct OrganizationRepository {
    private let client = SupabaseService.shared.supabaseClient

    func ensurePersonalOrgId() async throws -> UUID {
        let data = try await client.schema("api")
            .rpc("ensure_personal_org")
            .execute()
            .data
        return try decodeRPCUUID(data)
    }

    func insert(_ org: OrgRecord) async throws {
        struct Row: Encodable {
            let id: String
            let name: String
            let slug: String
            let image_url: String?
            let parent_id: String?
            let created_by: String
            let created_at: String
            let updated_at: String
            let meta: [String: JSONValue]
        }

        try await client.schema("api").from("org")
            .insert(
                Row(
                    id: org.id.uuidString,
                    name: org.name,
                    slug: org.slug,
                    image_url: org.imageUrl,
                    parent_id: org.parentId?.uuidString,
                    created_by: org.createdBy.uuidString,
                    created_at: Formatters.iso8601.string(from: org.createdAt),
                    updated_at: Formatters.iso8601.string(from: org.updatedAt),
                    meta: org.meta
                )
            )
            .execute()
    }

    func update(_ org: OrgRecord) async throws {
        struct Row: Encodable {
            let name: String
            let image_url: String?
            let parent_id: String?
            let updated_at: String
            let meta: [String: JSONValue]
        }

        try await client.schema("api").from("org")
            .update(
                Row(
                    name: org.name,
                    image_url: org.imageUrl,
                    parent_id: org.parentId?.uuidString,
                    updated_at: Formatters.iso8601.string(from: org.updatedAt),
                    meta: org.meta
                )
            )
            .eq("id", value: org.id.uuidString)
            .execute()
    }

    func delete(id: UUID) async throws {
        try await client.schema("api").from("org")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    func list() async throws -> [OrgRecord] {
        let data = try await client.schema("api").from("org")
            .select(DB.orgSelect)
            .order("name")
            .execute()
            .data
        return try DB.decoder.decode([OrgRecord].self, from: data)
    }

    func get(id: UUID) async throws -> OrgRecord? {
        let data = try await client.schema("api").from("org")
            .select(DB.orgSelect)
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
            .data
        return try DB.decoder.decode([OrgRecord].self, from: data).first
    }

    func members(orgId: UUID) async throws -> [OrgMemberRecord] {
        let select = "\(DB.orgMemberSelect), user:user_id(first_name, last_name, email, avatar_url)"
        let data = try await client.schema("api").from("org_member")
            .select(select)
            .eq("org_id", value: orgId.uuidString)
            .execute()
            .data
        return try DB.decoder.decode([OrgMemberRecord].self, from: data)
    }

    func memberships(userId: UUID) async throws -> [OrgMemberRecord] {
        let data = try await client.schema("api").from("org_member")
            .select(DB.orgMemberSelect)
            .eq("user_id", value: userId.uuidString)
            .execute()
            .data
        return try DB.decoder.decode([OrgMemberRecord].self, from: data)
    }

    func insertMember(orgId: UUID, userId: UUID, role: OrgRole = .member) async throws {
        struct Row: Encodable {
            let id: String
            let org_id: String
            let user_id: String
            let role: String
            let joined_at: String
        }

        try await client.schema("api").from("org_member")
            .insert(
                Row(
                    id: UUID().uuidString,
                    org_id: orgId.uuidString,
                    user_id: userId.uuidString,
                    role: role.rawValue,
                    joined_at: Formatters.iso8601.string(from: .now)
                )
            )
            .execute()
    }

    func hasMembership(orgId: UUID, userId: UUID) async throws -> Bool {
        struct Row: Decodable {
            let id: UUID
        }

        let data = try await client.schema("api").from("org_member")
            .select("id")
            .eq("org_id", value: orgId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .limit(1)
            .execute()
            .data

        return !(try DB.decoder.decode([Row].self, from: data)).isEmpty
    }

    func updateMemberRole(orgId: UUID, userId: UUID, role: OrgRole) async throws {
        try await client.schema("api").from("org_member")
            .update(["role": role.rawValue])
            .eq("org_id", value: orgId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

    func removeMember(orgId: UUID, userId: UUID) async throws {
        try await client.schema("api").from("org_member")
            .delete()
            .eq("org_id", value: orgId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

    func removeMemberships(userId: UUID) async throws {
        try await client.schema("api").from("org_member")
            .delete()
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

    func lookupUser(id userId: UUID) async throws -> User? {
        struct Row: Decodable {
            let id: String
            let email: String
            let first_name: String?
            let last_name: String?
            let role: String
            let avatar_url: String?
        }

        let data = try await client.from("users")
            .select("id, email, first_name, last_name, role, avatar_url")
            .eq("id", value: userId.uuidString)
            .limit(1)
            .execute()
            .data
        guard let row = try JSONDecoder().decode([Row].self, from: data).first,
              let id = UUID(uuidString: row.id) else {
            return nil
        }

        return User(
            id: id,
            email: row.email,
            firstName: row.first_name,
            lastName: row.last_name,
            role: User.UserRole(rawValue: row.role) ?? .user,
            avatarUrl: row.avatar_url
        )
    }

    func lookupUser(email: String) async throws -> User? {
        struct Row: Decodable {
            let id: String
            let email: String
            let first_name: String?
            let last_name: String?
            let role: String
            let avatar_url: String?
        }

        let data = try await client.from("users")
            .select("id, email, first_name, last_name, role, avatar_url")
            .ilike("email", pattern: email)
            .limit(1)
            .execute()
            .data
        guard let row = try JSONDecoder().decode([Row].self, from: data).first,
              let id = UUID(uuidString: row.id) else {
            return nil
        }

        return User(
            id: id,
            email: row.email,
            firstName: row.first_name,
            lastName: row.last_name,
            role: User.UserRole(rawValue: row.role) ?? .user,
            avatarUrl: row.avatar_url
        )
    }

    func searchCompanies(query: String, limit: Int) async -> [Company] {
        do {
            let data = try await client.schema("api").from("org")
                .select(DB.orgSelect)
                .ilike("name", pattern: "%\(query)%")
                .not("slug", operator: .ilike, value: "personal-%")
                .order("name")
                .limit(limit)
                .execute()
                .data
            let orgs = try DB.decoder.decode([OrgRecord].self, from: data)
            return orgs.map { $0.toCompany(memberCount: 0) }
        } catch {
            return []
        }
    }

    func searchPeople(query: String, limit: Int) async -> [User] {
        do {
            let data = try await client
                .schema("api")
                .from("users")
                .select("id, email, first_name, last_name, role, phone_number, avatar_url, department, position")
                .or("first_name.ilike.%\(query)%,last_name.ilike.%\(query)%,email.ilike.%\(query)%")
                .order("first_name")
                .limit(limit)
                .execute()
                .data

            guard let records = try? JSONDecoder().decode([UserResponseWithNames].self, from: data) else {
                return []
            }

            return records.compactMap { record in
                guard let id = UUID(uuidString: record.id) else { return nil }
                return User(
                    id: id,
                    email: record.email,
                    firstName: record.first_name,
                    lastName: record.last_name,
                    role: User.UserRole(rawValue: record.role) ?? .user,
                    phoneNumber: record.phone_number,
                    avatarUrl: record.avatar_url,
                    department: record.department,
                    position: record.position
                )
            }
        } catch {
            return []
        }
    }

    private func decodeRPCUUID(_ data: Data) throws -> UUID {
        if let id = try? JSONDecoder().decode(UUID.self, from: data) {
            return id
        }
        if let idText = try? JSONDecoder().decode(String.self, from: data),
           let id = UUID(uuidString: idText) {
            return id
        }

        let json = try JSONSerialization.jsonObject(with: data)
        if let idText = json as? String, let id = UUID(uuidString: idText) {
            return id
        }
        if let dict = json as? [String: Any] {
            for (_, value) in dict {
                if let idText = value as? String, let id = UUID(uuidString: idText) {
                    return id
                }
            }
        }

        throw NSError(domain: "OrganizationRepository", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid ensure_personal_org response"])
    }
}
