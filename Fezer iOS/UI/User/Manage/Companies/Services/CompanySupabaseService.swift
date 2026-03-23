import Foundation
import Supabase
import UIKit

final class CompanySupabaseService: ObservableObject {
	static let shared = CompanySupabaseService()
	private init() {}

	private let supabase = SupabaseService.shared.supabaseClient
	private let iso = ISO8601DateFormatter()

	// MARK: - Companies
	/// Companies the current user belongs to (for inventory "Add to" picker).
	@MainActor
	func fetchMyCompanies() async throws -> [Company] {
		guard let userId = AuthManager.shared.currentUser?.id else { return [] }
		let rows: [CompanyMemberRow] = try await supabase
			.schema("api")
			.from("company_members")
			.select("company_id")
			.eq("user_id", value: userId.uuidString)
			.execute()
			.value
		let ids = rows.compactMap { UUID(uuidString: $0.company_id) }
		guard !ids.isEmpty else { return [] }
		let response: [CompanyWithCountsResponse] = try await supabase
			.schema("api")
			.from("company_with_counts")
			.select("id, name, is_active, created_at, created_by, updated_at, member_count, image_url")
			.in("id", value: ids.map(\.uuidString))
			.order("name", ascending: true)
			.execute()
			.value
		return response.compactMap { r in
			guard let id = UUID(uuidString: r.id),
				  let createdBy = UUID(uuidString: r.created_by) else { return nil }
			let createdAt = Formatters.parseISO8601(r.created_at)
			let updatedAt = Formatters.parseISO8601(r.updated_at)
			return Company(id: id, name: r.name, isActive: r.is_active ?? true, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: r.member_count, imageUrl: r.image_url)
		}
	}

	/// Companies the current user created (default list in Organization).
	@MainActor
	func fetchCompaniesCreatedByMe() async throws -> [Company] {
		guard let userId = AuthManager.shared.currentUser?.id else { return [] }
		let response: [CompanyWithCountsResponse] = try await supabase
			.schema("api")
			.from("company_with_counts")
			.select("id, name, is_active, created_at, created_by, updated_at, member_count, image_url")
			.eq("created_by", value: userId.uuidString)
			.order("created_at", ascending: false)
			.execute()
			.value
		return response.compactMap { r in
			guard let id = UUID(uuidString: r.id),
					let createdBy = UUID(uuidString: r.created_by) else { return nil }
			let createdAt = Formatters.parseISO8601(r.created_at)
			let updatedAt = Formatters.parseISO8601(r.updated_at)
			return Company(id: id, name: r.name, isActive: r.is_active ?? true, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: r.member_count, imageUrl: r.image_url)
		}
	}

	func fetchCompanies() async throws -> [Company] {
		let response: [CompanyWithCountsResponse] = try await supabase
			.schema("api")
			.from("company_with_counts")
			.select("id, name, is_active, created_at, created_by, updated_at, member_count, image_url")
			.order("created_at", ascending: false)
			.execute()
			.value

		return response.compactMap { r in
			guard let id = UUID(uuidString: r.id),
					let createdBy = UUID(uuidString: r.created_by) else { return nil }
			let createdAt = Formatters.parseISO8601(r.created_at)
			let updatedAt = Formatters.parseISO8601(r.updated_at)
			return Company(id: id, name: r.name, isActive: r.is_active ?? true, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: r.member_count, imageUrl: r.image_url)
		}
	}

	func createCompany(name: String, createdBy: UUID) async throws -> Company {
		let now = iso.string(from: Date())
		let id = UUID()
		let insert = CompanyInsert(id: id.uuidString, name: name, is_active: true, created_by: createdBy.uuidString, created_at: now, updated_at: now)
		_ = try await supabase.schema("api").from("companies").insert(insert).execute()
		return Company(id: id, name: name, isActive: true, createdAt: iso.date(from: now) ?? Date(), createdBy: createdBy, updatedAt: iso.date(from: now) ?? Date(), memberCount: 0, imageUrl: nil)
	}

	func updateCompany(_ c: Company) async throws {
		let body = CompanyUpdate(name: c.name, is_active: c.isActive, updated_at: iso.string(from: Date()), image_url: c.imageUrl)
		_ = try await supabase.schema("api").from("companies").update(body).eq("id", value: c.id.uuidString).execute()
	}

	func deleteCompany(id: UUID) async throws {
		_ = try await supabase.schema("api").from("companies").delete().eq("id", value: id.uuidString).execute()
	}

	/// Fetch a single company by id (e.g. for refreshing detail view after avatar upload).
	/// Fetches from companies table directly (like ToolService) to ensure image_url is always returned.
	func fetchCompany(id: UUID) async throws -> Company? {
		let response: [CompanyResponse] = try await supabase
			.schema("api")
			.from("companies")
			.select("id, name, is_active, created_at, created_by, updated_at, image_url, parent_company_id")
			.eq("id", value: id.uuidString)
			.limit(1)
			.execute()
			.value
		guard let r = response.first,
			  let createdBy = UUID(uuidString: r.created_by) else { return nil }
		let createdAt = Formatters.parseISO8601(r.created_at)
		let updatedAt = Formatters.parseISO8601(r.updated_at)
		let memberCount = try await fetchMemberCount(companyId: id)
		return Company(id: id, name: r.name, isActive: r.is_active, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: memberCount, imageUrl: r.image_url, parentCompanyId: r.parent_company_id.flatMap { UUID(uuidString: $0) })
	}

	private func fetchMemberCount(companyId: UUID) async throws -> Int {
		struct IdRow: Codable { let id: String }
		let rows: [IdRow] = try await supabase
			.schema("api")
			.from("company_members")
			.select("id")
			.eq("company_id", value: companyId.uuidString)
			.execute()
			.value
		return rows.count
	}

	// MARK: - Company Image (avatar)

	func uploadCompanyImage(_ image: UIImage, for companyId: UUID) async throws -> String {
		guard let imageData = image.jpegData(compressionQuality: 0.8) else {
			throw NSError(domain: "CompanySupabaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to process image"])
		}
		let path = "companies/\(companyId.uuidString)/avatar.jpg"
		let bucket = supabase.storage.from("photos")
		_ = try? await bucket.remove(paths: [path])
		_ = try await bucket.upload(path, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: false))
		let publicURL = try bucket.getPublicURL(path: path)
		let urlString = publicURL.absoluteString
		let update = CompanyUpdate(name: nil, is_active: nil, updated_at: iso.string(from: Date()), image_url: urlString)
		_ = try await supabase.schema("api").from("companies").update(update).eq("id", value: companyId.uuidString).execute()
		return urlString
	}

	func loadCompanyImage(from urlString: String) async -> UIImage? {
		await ToolService.shared.loadToolImage(from: urlString)
	}

	func deleteCompanyImage(for companyId: UUID) async throws {
		let path = "companies/\(companyId.uuidString)/avatar.jpg"
		_ = try await supabase.storage.from("photos").remove(paths: [path])
		let update = CompanyUpdate(name: nil, is_active: nil, updated_at: iso.string(from: Date()), image_url: nil, encodeImageUrlAsNull: true)
		_ = try await supabase.schema("api").from("companies").update(update).eq("id", value: companyId.uuidString).execute()
	}

    // MARK: - Helpers
    /// Find a company by name (case-insensitive). Returns nil if not found.
    func findCompanyByName(_ name: String) async throws -> Company? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let slug = trimmed.lowercased().replacingOccurrences(of: " ", with: "-")

        let resp: [CompanyResponse] = try await supabase
            .schema("api")
            .from("companies")
            .select("id, name, is_active, created_at, created_by, updated_at, image_url, parent_company_id")
            .eq("slug", value: slug)
            .limit(1)
            .execute()
            .value

        guard let r = resp.first,
              let id = UUID(uuidString: r.id),
              let createdBy = UUID(uuidString: r.created_by) else { return nil }
        let createdAt = Formatters.parseISO8601(r.created_at)
        let updatedAt = Formatters.parseISO8601(r.updated_at)
        return Company(id: id, name: r.name, isActive: r.is_active, createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt, memberCount: 0, imageUrl: r.image_url, parentCompanyId: r.parent_company_id.flatMap { UUID(uuidString: $0) })
    }

    /// Ensure a membership exists; no-op if already present
    func ensureMembership(companyId: UUID, userId: UUID) async throws {
        // Check if exists
        struct ExistsRow: Codable { let id: String }
        let existing: [ExistsRow] = try await supabase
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
            position_id: nil,
            joined_at: iso.string(from: Date())
        )
        _ = try await supabase.schema("api").from("company_members").insert(insert).execute()
    }

    /// Remove all company memberships for a user
    func removeAllMemberships(for userId: UUID) async throws {
        _ = try await supabase
            .schema("api")
            .from("company_members")
            .delete()
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

	// MARK: - Members
	func fetchMembers(companyId: UUID) async throws -> [CompanyMember] {
		let resp: [CompanyMemberResponse] = try await supabase
			.schema("api")
			.from("company_members")
			.select("id, company_id, user_id, role, position_id, joined_at, user:users!company_members_user_id_fkey(first_name, last_name, email, role, avatar_url), position:positions!company_members_position_id_fkey(id, name)")
			.eq("company_id", value: companyId.uuidString)
			.order("joined_at", ascending: true)
			.execute()
			.value
		return resp.compactMap { r in
			guard let userId = UUID(uuidString: r.user_id) else { return nil }
			let user = User(
				id: userId,
				email: r.user?.email ?? "",
				firstName: r.user?.first_name,
				lastName: r.user?.last_name,
				role: User.UserRole(rawValue: r.user?.role ?? "user") ?? .user,
				avatarUrl: r.user?.avatar_url
			)
			let positionId = r.position_id.flatMap { UUID(uuidString: $0) }
			let positionName = r.position?.name
			return CompanyMember(id: userId, user: user, positionId: positionId, positionName: positionName)
		}
	}

	func addMember(companyId: UUID, user: User, positionId: UUID? = nil) async throws {
		let insert = CompanyMemberInsert(
			id: UUID().uuidString,
			company_id: companyId.uuidString,
			user_id: user.id.uuidString,
			role: "member",
			position_id: positionId?.uuidString,
			joined_at: iso.string(from: Date())
		)
		_ = try await supabase.schema("api").from("company_members").insert(insert).execute()
	}

	func updateMemberPosition(companyId: UUID, userId: UUID, positionId: UUID?) async throws {
		let update = CompanyMemberPositionUpdate(position_id: positionId?.uuidString)
		_ = try await supabase
			.schema("api")
			.from("company_members")
			.update(update)
			.eq("company_id", value: companyId.uuidString)
			.eq("user_id", value: userId.uuidString)
			.execute()
	}

	func removeMember(companyId: UUID, userId: UUID) async throws {
		_ = try await supabase.schema("api").from("company_members").delete().eq("company_id", value: companyId.uuidString).eq("user_id", value: userId.uuidString).execute()
	}

	/// Fetch all people (users) across companies the current user belongs to. Deduplicates by user id.
	func fetchAllPeopleForUserCompanies() async throws -> [User] {
		let companies = try await fetchCompanies()
		var seen = Set<UUID>()
		var result: [User] = []
		for company in companies {
			let members = try await fetchMembers(companyId: company.id)
			for member in members {
				if seen.insert(member.user.id).inserted {
					result.append(member.user)
				}
			}
		}
		return result.sorted { ($0.displayName, $0.id.uuidString) < ($1.displayName, $1.id.uuidString) }
	}
}


