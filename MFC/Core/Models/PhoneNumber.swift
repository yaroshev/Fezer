import Foundation

// MARK: - PhoneNumber Model
struct PhoneNumber: Identifiable, Codable, Hashable {
    let id: UUID
    let userId: UUID
    var phoneNumber: String
    var phoneType: PhoneType
    var isPrimary: Bool
    let createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        userId: UUID,
        phoneNumber: String,
        phoneType: PhoneType = .mobile,
        isPrimary: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.phoneNumber = phoneNumber
        self.phoneType = phoneType
        self.isPrimary = isPrimary
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    // Computed properties
    var displayText: String {
        if isPrimary {
            return "\(phoneNumber) (Primary \(phoneType.displayName))"
        } else {
            return "\(phoneNumber) (\(phoneType.displayName))"
        }
    }
    
    var formattedNumber: String {
        // Format phone number for display (basic US format)
        let digitsOnly = phoneNumber.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        if digitsOnly.count == 10 {
            let areaCode = String(digitsOnly.prefix(3))
            let exchange = String(digitsOnly.dropFirst(3).prefix(3))
            let number = String(digitsOnly.suffix(4))
            return "(\(areaCode)) \(exchange)-\(number)"
        }
        return phoneNumber
    }
}

// MARK: - PhoneType Enum
enum PhoneType: String, Codable, CaseIterable {
    case mobile = "mobile"
    case work = "work"
    case home = "home"
    case other = "other"
    
    var displayName: String {
        switch self {
        case .mobile:
            return "Mobile"
        case .work:
            return "Work"
        case .home:
            return "Home"
        case .other:
            return "Other"
        }
    }
    
    var iconName: String {
        switch self {
        case .mobile:
            return "iphone"
        case .work:
            return "building.2"
        case .home:
            return "house"
        case .other:
            return "phone"
        }
    }
}

// MARK: - Database Response Models
struct PhoneNumberResponse: Codable {
    let id: String
    let user_id: String
    let phone_number: String
    let phone_type: String
    let is_primary: Bool
    let created_at: String
    let updated_at: String
    
    func toPhoneNumber() -> PhoneNumber? {
        guard let phoneId = UUID(uuidString: id),
              let userId = UUID(uuidString: user_id) else { return nil }
        
        let phoneType = PhoneType(rawValue: phone_type) ?? .mobile
        let createdDate = ISO8601DateFormatter().date(from: created_at) ?? Date()
        let updatedDate = ISO8601DateFormatter().date(from: updated_at) ?? Date()
        
        return PhoneNumber(
            id: phoneId,
            userId: userId,
            phoneNumber: phone_number,
            phoneType: phoneType,
            isPrimary: is_primary,
            createdAt: createdDate,
            updatedAt: updatedDate
        )
    }
}

// MARK: - Database Insert/Update Models
struct PhoneNumberInsert: Codable {
    let id: String
    let user_id: String
    let phone_number: String
    let phone_type: String
    let is_primary: Bool
    let created_at: String
    let updated_at: String
    
    init(from phoneNumber: PhoneNumber) {
        self.id = phoneNumber.id.uuidString
        self.user_id = phoneNumber.userId.uuidString
        self.phone_number = phoneNumber.phoneNumber
        self.phone_type = phoneNumber.phoneType.rawValue
        self.is_primary = phoneNumber.isPrimary
        self.created_at = ISO8601DateFormatter().string(from: phoneNumber.createdAt)
        self.updated_at = ISO8601DateFormatter().string(from: phoneNumber.updatedAt)
    }
}

struct PhoneNumberUpdate: Codable {
    let phone_number: String?
    let phone_type: String?
    let is_primary: Bool?
    let updated_at: String
    
    init(phoneNumber: String? = nil, phoneType: PhoneType? = nil, isPrimary: Bool? = nil) {
        self.phone_number = phoneNumber
        self.phone_type = phoneType?.rawValue
        self.is_primary = isPrimary
        self.updated_at = ISO8601DateFormatter().string(from: Date())
    }
} 