import Foundation

struct Company: Identifiable, Codable, Hashable {
	let id: UUID
	var name: String
	var isActive: Bool
	let createdAt: Date
	let createdBy: UUID
	var updatedAt: Date
	var memberCount: Int = 0
}

// Responses
struct CompanyResponse: Codable {
	let id: String
	let name: String
	let is_active: Bool
	let created_at: String
	let created_by: String
	let updated_at: String
}

struct CompanyWithCountsResponse: Codable {
	let id: String
	let name: String
	let is_active: Bool
	let created_at: String
	let created_by: String
	let updated_at: String
	let member_count: Int
}

struct CompanyInsert: Codable {
	let id: String
	let name: String
	let is_active: Bool
	let created_by: String
	let created_at: String
	let updated_at: String
}

struct CompanyUpdate: Codable {
	let name: String?
	let is_active: Bool?
	let updated_at: String
}

struct CompanyMemberResponse: Codable {
	let id: String
	let company_id: String
	let user_id: String
	let role: String?
	let joined_at: String
	let user: UserInfo?

	struct UserInfo: Codable {
		let first_name: String?
		let last_name: String?
		let email: String?
		let role: String?
	}
}

struct CompanyMemberInsert: Codable {
	let id: String
	let company_id: String
	let user_id: String
	let role: String?
	let joined_at: String
}


