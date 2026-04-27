import Foundation

struct Company: Identifiable, Codable, Hashable {
	let id: UUID
	var name: String
	var isActive: Bool
	let createdAt: Date
	let createdBy: UUID
	var updatedAt: Date
	var memberCount: Int = 0
	var imageUrl: String?
	var parentCompanyId: UUID?
	/// From `api.org.meta` (public-facing copy for search & profile).
	var statement: String?
	var address: String?
	var phone: String?
	var website: String?
	var email: String?
}

struct CompanyMember: Identifiable, Hashable {
	let id: UUID
	let user: User
	let positionId: UUID?
	let positionName: String?

	var userId: UUID { user.id }
}

// MARK: - OrgRecord Bridge

extension OrgRecord {
    func toCompany(memberCount: Int = 0) -> Company {
        Company(
            id: id, name: name, isActive: true,
            createdAt: createdAt, createdBy: createdBy,
            updatedAt: updatedAt, memberCount: memberCount,
            imageUrl: imageUrl, parentCompanyId: parentId,
            statement: meta.string("statement"),
            address: meta.string("address"),
            phone: meta.string("phone"),
            website: meta.string("website"),
            email: meta.string("email")
        )
    }
}
