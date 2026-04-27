import Foundation

struct PhoneNumber: Identifiable, Codable, Hashable {
    let id: UUID
    let userId: UUID
    var phoneNumber: String
    var phoneType: PhoneType
    var isPrimary: Bool
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(), userId: UUID, phoneNumber: String,
        phoneType: PhoneType = .mobile, isPrimary: Bool = false,
        createdAt: Date = Date(), updatedAt: Date = Date()
    ) {
        self.id = id; self.userId = userId; self.phoneNumber = phoneNumber
        self.phoneType = phoneType; self.isPrimary = isPrimary
        self.createdAt = createdAt; self.updatedAt = updatedAt
    }

    var displayText: String {
        isPrimary ? "\(phoneNumber) (Primary \(phoneType.displayName))" : "\(phoneNumber) (\(phoneType.displayName))"
    }

    var formattedNumber: String {
        let digits = phoneNumber.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        if digits.count == 10 {
            return "(\(digits.prefix(3))) \(digits.dropFirst(3).prefix(3))-\(digits.suffix(4))"
        }
        return phoneNumber
    }
}

enum PhoneType: String, Codable, CaseIterable {
    case mobile, work, home, other

    var displayName: String { rawValue.capitalized }
    var iconName: String {
        switch self {
        case .mobile: return "iphone"
        case .work: return "building.2"
        case .home: return "house"
        case .other: return "phone"
        }
    }
}
