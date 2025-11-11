import Foundation
import Supabase

final class CompanySupabaseService: ObservableObject {
	static let shared = CompanySupabaseService()
	private init() {}

	private let supabase = SupabaseService.shared.supabaseClient
	private let iso = ISO8601DateFormatter()

	// MARK: - Companies
	func fetchCompanies() async throws -> [Company] {
		let response: [CompanyWithCountsResponse] = try await supabase
			.database
			.schema("api")
			.from("company_with_counts")
			.select("*")
			.order("created_at", ascending: false)
			.execute()
			.value

		return response.compactMap { r in
			guard let id = UUID(uuidString: r.id),
					let createdBy = UUID(uuidString: r.created_by),
					let createdAt = iso.date(from: r.created_at),
					let updatedAt = iso.date(from: r.updated_at) else { return nil }
			return Company(id: id, name: r.name, isActive: r.is_active, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: r.member_count)
		}
	}

	func createCompany(name: String, createdBy: UUID) async throws -> Company {
		let now = iso.string(from: Date())
		let id = UUID()
		let insert = CompanyInsert(id: id.uuidString, name: name, is_active: true, created_by: createdBy.uuidString, created_at: now, updated_at: now)
		_ = try await supabase.database.schema("api").from("companies").insert(insert).execute()
		return Company(id: id, name: name, isActive: true, createdAt: iso.date(from: now) ?? Date(), createdBy: createdBy, updatedAt: iso.date(from: now) ?? Date(), memberCount: 0)
	}

	func updateCompany(_ c: Company) async throws {
		let body = CompanyUpdate(name: c.name, is_active: c.isActive, updated_at: iso.string(from: Date()))
		_ = try await supabase.database.schema("api").from("companies").update(body).eq("id", value: c.id.uuidString).execute()
	}

	func deleteCompany(id: UUID) async throws {
		_ = try await supabase.database.schema("api").from("companies").delete().eq("id", value: id.uuidString).execute()
	}

    // MARK: - Helpers
    /// Find a company by name (case-insensitive). Returns nil if not found.
    func findCompanyByName(_ name: String) async throws -> Company? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let slug = trimmed.lowercased().replacingOccurrences(of: " ", with: "-")

        let resp: [CompanyResponse] = try await supabase.database
            .schema("api")
            .from("companies")
            .select("id, name, is_active, created_at, created_by, updated_at")
            .eq("slug", value: slug)
            .limit(1)
            .execute()
            .value

        guard let r = resp.first,
              let id = UUID(uuidString: r.id),
              let createdBy = UUID(uuidString: r.created_by),
              let createdAt = iso.date(from: r.created_at),
              let updatedAt = iso.date(from: r.updated_at) else { return nil }

        return Company(id: id, name: r.name, isActive: r.is_active, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: 0)
    }

    /// Ensure a membership exists; no-op if already present
    func ensureMembership(companyId: UUID, userId: UUID) async throws {
        // Check if exists
        struct ExistsRow: Codable { let id: String }
        let existing: [ExistsRow] = try await supabase.database
            .schema("api")
            .from("company_members")
            .select("id")
            .eq("company_id", value: companyId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .limit(1)
            .execute()
            .value
        if existing.first != nil { return }

        let insert = CompanyMemberInsert(
            id: UUID().uuidString,
            company_id: companyId.uuidString,
            user_id: userId.uuidString,
            role: "member",
            joined_at: iso.string(from: Date())
        )
        _ = try await supabase.database.schema("api").from("company_members").insert(insert).execute()
    }

    /// Remove all company memberships for a user
    func removeAllMemberships(for userId: UUID) async throws {
        _ = try await supabase.database
            .schema("api")
            .from("company_members")
            .delete()
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

	// MARK: - Members
	func fetchMembers(companyId: UUID) async throws -> [User] {
		let resp: [CompanyMemberResponse] = try await supabase.database.schema("api").from("company_members").select("id, company_id, user_id, role, joined_at, user:users!company_members_user_id_fkey(first_name, last_name, email, role)").eq("company_id", value: companyId.uuidString).order("joined_at", ascending: true).execute().value
		let formatter = DateFormatter(); formatter.dateFormat = "yyyy-MM-dd"
		return resp.map { r in
			User(
				id: UUID(uuidString: r.user_id) ?? UUID(),
				email: r.user?.email ?? "",
				firstName: r.user?.first_name,
				lastName: r.user?.last_name,
				role: User.UserRole(rawValue: r.user?.role ?? "user") ?? .user
			)
		}
	}

	func addMember(companyId: UUID, user: User) async throws {
		let insert = CompanyMemberInsert(id: UUID().uuidString, company_id: companyId.uuidString, user_id: user.id.uuidString, role: "member", joined_at: iso.string(from: Date()))
		_ = try await supabase.database.schema("api").from("company_members").insert(insert).execute()
	}

	func removeMember(companyId: UUID, userId: UUID) async throws {
		_ = try await supabase.database.schema("api").from("company_members").delete().eq("company_id", value: companyId.uuidString).eq("user_id", value: userId.uuidString).execute()
	}
}


