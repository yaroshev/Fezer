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
}

// Responses
struct CompanyResponse: Codable {
	let id: String
	let name: String
	let is_active: Bool
	let created_at: String
	let created_by: String
	let updated_at: String
	let image_url: String?
	let parent_company_id: String?
}

struct CompanyWithCountsResponse: Codable {
	let id: String
	let name: String
	let is_active: Bool?
	let created_at: String
	let created_by: String
	let updated_at: String
	let member_count: Int
	let image_url: String?

	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		id = try c.decode(String.self, forKey: .id)
		name = try c.decode(String.self, forKey: .name)
		is_active = try c.decodeIfPresent(Bool.self, forKey: .is_active)
		created_at = try c.decode(String.self, forKey: .created_at)
		created_by = try c.decode(String.self, forKey: .created_by)
		updated_at = try c.decode(String.self, forKey: .updated_at)
		image_url = try c.decodeIfPresent(String.self, forKey: .image_url)
		// member_count can come as Int or String (Postgres bigint)
		if let n = try? c.decode(Int.self, forKey: .member_count) {
			member_count = n
		} else if let s = try? c.decode(String.self, forKey: .member_count), let n = Int(s) {
			member_count = n
		} else {
			member_count = 0
		}
	}

	enum CodingKeys: String, CodingKey {
		case id, name, is_active, created_at, created_by, updated_at, member_count, image_url
	}
}

struct CompanyInsert: Codable {
	let id: String
	let name: String
	let is_active: Bool
	let created_by: String
	let created_at: String
	let updated_at: String
}

struct CompanyUpdate: Encodable {
	let name: String?
	let is_active: Bool?
	let updated_at: String
	let image_url: String?
	let encodeImageUrlAsNull: Bool

	init(name: String? = nil, is_active: Bool? = nil, updated_at: String, image_url: String? = nil, encodeImageUrlAsNull: Bool = false) {
		self.name = name
		self.is_active = is_active
		self.updated_at = updated_at
		self.image_url = image_url
		self.encodeImageUrlAsNull = encodeImageUrlAsNull
	}

	enum CodingKeys: String, CodingKey {
		case name, is_active, updated_at, image_url
	}

	func encode(to encoder: Encoder) throws {
		var c = encoder.container(keyedBy: CodingKeys.self)
		try c.encodeIfPresent(name, forKey: .name)
		try c.encodeIfPresent(is_active, forKey: .is_active)
		try c.encode(updated_at, forKey: .updated_at)
		if encodeImageUrlAsNull {
			try c.encodeNil(forKey: .image_url)
		} else if let url = image_url {
			try c.encode(url, forKey: .image_url)
		}
	}
}

struct CompanyMemberResponse: Codable {
	let id: String
	let company_id: String
	let user_id: String
	let role: String?
	let position_id: String?  // Optional: column added in migration
	let joined_at: String
	let user: UserInfo?
	let position: PositionInfo?  // Optional: nested join

	struct UserInfo: Codable {
		let first_name: String?
		let last_name: String?
		let email: String?
		let role: String?
		let avatar_url: String?
	}

	struct PositionInfo: Codable {
		let id: String?
		let name: String?
	}
}

struct CompanyMemberInsert: Codable {
	let id: String
	let company_id: String
	let user_id: String
	let role: String?
	let position_id: String?
	let joined_at: String
}

struct CompanyMemberRow: Codable {
	let company_id: String
}

/// Member with optional position assignment.
struct CompanyMember: Identifiable {
	let id: UUID
	let user: User
	let positionId: UUID?
	let positionName: String?

	var userId: UUID { user.id }
}

struct CompanyMemberPositionUpdate: Encodable {
	let position_id: String?

	enum CodingKeys: String, CodingKey { case position_id }

	func encode(to encoder: Encoder) throws {
		var c = encoder.container(keyedBy: CodingKeys.self)
		if let id = position_id {
			try c.encode(id, forKey: .position_id)
		} else {
			try c.encodeNil(forKey: .position_id)
		}
	}
}


