import Foundation
import Supabase
import UIKit

final class CompanySupabaseService {
	static let shared = CompanySupabaseService()
	private init() {}

	private let supabase = SupabaseService.shared.supabaseClient

	// MARK: - Companies (V2: api.org)

	@MainActor
	func fetchMyCompanies() async throws -> [Company] {
		guard let userId = AuthManager.shared.currentUser?.id else { return [] }
		let memberships = try await Store.shared.memberships(userId: userId)
		let orgIds = Set(memberships.map(\.orgId))
		let orgs = try await Store.shared.orgs()
			.filter { orgIds.contains($0.id) }
			.filter { !$0.slug.hasPrefix("personal-") }
			.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
		var result: [Company] = []
		for org in orgs {
			let memberCount = try await fetchMemberCount(companyId: org.id)
			result.append(org.toCompany(memberCount: memberCount))
		}
		return result
	}

	@MainActor
	func fetchCompaniesCreatedByMe() async throws -> [Company] {
		guard let userId = AuthManager.shared.currentUser?.id else { return [] }
		let orgs = try await Store.shared.orgs()
			.filter { $0.createdBy == userId }
			.filter { !$0.slug.hasPrefix("personal-") }
			.sorted { $0.createdAt > $1.createdAt }
		var result: [Company] = []
		for org in orgs {
			let memberCount = try await fetchMemberCount(companyId: org.id)
			result.append(org.toCompany(memberCount: memberCount))
		}
		return result
	}

	func fetchCompanies() async throws -> [Company] {
		let orgs = try await Store.shared.orgs()
			.filter { !$0.slug.hasPrefix("personal-") }
			.sorted { $0.createdAt > $1.createdAt }
		var result: [Company] = []
		for org in orgs {
			let memberCount = try await fetchMemberCount(companyId: org.id)
			result.append(org.toCompany(memberCount: memberCount))
		}
		return result
	}

	func createCompany(name: String, createdBy: UUID) async throws -> Company {
		let nowDate = Date()
		let id = UUID()
		let slug = name.lowercased()
			.replacingOccurrences(of: " ", with: "-")
			.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name.lowercased()

		let org = Org(
			id: id,
			name: name,
			slug: slug,
			imageUrl: nil,
			parentId: nil,
			createdBy: createdBy,
			createdAt: nowDate,
			updatedAt: nowDate,
			meta: [:]
		)
		try await Store.shared.insert(org)

		try await Store.shared.insertMember(orgId: id, userId: createdBy, role: .owner)

		return Company(
			id: id, name: name, isActive: true,
			createdAt: nowDate, createdBy: createdBy,
			updatedAt: nowDate, memberCount: 1, imageUrl: nil,
			statement: nil, address: nil, phone: nil, website: nil, email: nil
		)
	}

	func updateCompany(_ c: Company) async throws {
		guard var org = try await Store.shared.org(id: c.id) else {
			throw NSError(domain: "CompanySupabaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Company not found"])
		}
		org.name = c.name
		org.imageUrl = c.imageUrl
		org.updatedAt = Date()
		org.meta.put("statement", .from(c.statement))
		org.meta.put("address", .from(c.address))
		org.meta.put("phone", .from(c.phone))
		org.meta.put("website", .from(c.website))
		org.meta.put("email", .from(c.email))
		try await Store.shared.update(org)
	}

	func deleteCompany(id: UUID) async throws {
		try await Store.shared.delete(orgId: id)
	}

	func fetchCompany(id: UUID) async throws -> Company? {
		guard let org = try await Store.shared.org(id: id) else { return nil }
		let memberCount = try await fetchMemberCount(companyId: id)
		return org.toCompany(memberCount: memberCount)
	}

	private func fetchMemberCount(companyId: UUID) async throws -> Int {
		let members = try await Store.shared.members(orgId: companyId)
		return members.count
	}

	// MARK: - Company Image (avatar)

	func uploadCompanyImage(_ image: UIImage, for companyId: UUID) async throws -> String {
		guard let imageData = image.jpegData(compressionQuality: 0.8) else {
			throw NSError(domain: "CompanySupabaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to process image"])
		}
		let path = "companies/\(companyId.uuidString)/avatar.jpg"
		let bucket = supabase.storage.from("photos")
		_ = try? await bucket.remove(paths: [path])
		_ = try await bucket.upload(path, data: imageData, options: FileOptions(
			cacheControl: StorageCacheControl.revalidatedHourly,
			contentType: "image/jpeg",
			upsert: false
		))
		let publicURL = try bucket.getPublicURL(path: path)
		let urlString = publicURL.absoluteString
		guard var org = try await Store.shared.org(id: companyId) else {
			throw NSError(domain: "CompanySupabaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Company not found"])
		}
		org.imageUrl = urlString
		org.updatedAt = Date()
		try await Store.shared.update(org)
		return urlString
	}

	func loadCompanyImage(from urlString: String) async -> UIImage? {
		await ToolService.shared.loadToolImage(from: urlString)
	}

	func deleteCompanyImage(for companyId: UUID) async throws {
		let path = "companies/\(companyId.uuidString)/avatar.jpg"
		_ = try await supabase.storage.from("photos").remove(paths: [path])
		guard var org = try await Store.shared.org(id: companyId) else {
			throw NSError(domain: "CompanySupabaseService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Company not found"])
		}
		org.imageUrl = nil
		org.updatedAt = Date()
		try await Store.shared.update(org)
	}

	// MARK: - Helpers

	func findCompanyByName(_ name: String) async throws -> Company? {
		let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		let slug = trimmed.lowercased().replacingOccurrences(of: " ", with: "-")
		guard let org = try await Store.shared.orgs().first(where: { $0.slug == slug }) else { return nil }
		return org.toCompany()
	}

	func ensureMembership(companyId: UUID, userId: UUID) async throws {
		if try await Store.shared.hasMembership(orgId: companyId, userId: userId) { return }

		try await Store.shared.insertMember(orgId: companyId, userId: userId, role: .member)
	}

	func removeAllMemberships(for userId: UUID) async throws {
		try await Store.shared.removeMemberships(userId: userId)
	}

	// MARK: - Members (V2: api.org_member)

	func fetchMembers(companyId: UUID) async throws -> [CompanyMember] {
		let members = try await Store.shared.members(orgId: companyId)
			.sorted { $0.joinedAt < $1.joinedAt }
		var result: [CompanyMember] = []
		for m in members {
			if let user = try await Store.shared.lookupUser(m.userId) {
				result.append(CompanyMember(id: user.id, user: user, positionId: nil, positionName: nil))
			}
		}
		return result
	}

	func addMember(companyId: UUID, user: User, positionId: UUID? = nil) async throws {
		try await Store.shared.insertMember(orgId: companyId, userId: user.id, role: .member)
	}

	func updateMemberPosition(companyId: UUID, userId: UUID, positionId: UUID?) async throws {
		// Positions are now stored as objects; role updates are handled via org_member.role
	}

	func removeMember(companyId: UUID, userId: UUID) async throws {
		try await Store.shared.removeMember(orgId: companyId, userId: userId)
	}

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
