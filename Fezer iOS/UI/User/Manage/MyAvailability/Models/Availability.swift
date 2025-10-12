import Foundation

// MARK: - Availability Model
struct Availability: Identifiable, Codable, Hashable {
    let id: UUID
    let userId: UUID
    var date: Date
    var isAvailable: Bool
    var startTime: Date?
    var endTime: Date?
    var overtime: Bool
    let createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        userId: UUID,
        date: Date,
        isAvailable: Bool = true,
        startTime: Date? = nil,
        endTime: Date? = nil,
        overtime: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.date = date
        self.isAvailable = isAvailable
        self.startTime = startTime
        self.endTime = endTime
        self.overtime = overtime
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    // MARK: - Helpers
    
    var dayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }
    
    var displayDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
    
    // Returns the day of the month as a string (e.g., "10")
    var dayNumber: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }
}

// MARK: - Database Response Models
struct AvailabilityResponse: Codable {
    let id: String
    let user_id: String
    let date: String
    let is_available: Bool
    let start_time: String?
    let end_time: String?
    let overtime: Bool
    let created_at: String
    let updated_at: String?
    
    func toAvailability() -> Availability? {
        guard
            let id = UUID(uuidString: self.id),
            let userId = UUID(uuidString: self.user_id),
            let dateOnly = Self.dateOnlyFormatter.date(from: date),
            let createdAt = ISO8601DateFormatter().date(from: created_at)
        else { return nil }
        
        let start = start_time != nil ? Self.timeFormatter.date(from: start_time!) : nil
        let end = end_time != nil ? Self.timeFormatter.date(from: end_time!) : nil
        let updated = updated_at != nil ? ISO8601DateFormatter().date(from: updated_at!) : createdAt
        
        return Availability(
            id: id,
            userId: userId,
            date: dateOnly,
            isAvailable: is_available,
            startTime: start,
            endTime: end,
            overtime: overtime,
            createdAt: createdAt,
            updatedAt: updated ?? createdAt
        )
    }
    
    private static let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
    
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
}

// MARK: - Database Insert / Update Models

struct AvailabilityInsert: Codable {
    let id: String
    let user_id: String
    let date: String
    let is_available: Bool
    let start_time: String?
    let end_time: String?
    let overtime: Bool
    let created_at: String
    let updated_at: String
    
    init(from availability: Availability) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"
        timeFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        
        self.id = availability.id.uuidString
        self.user_id = availability.userId.uuidString
        self.date = dateFormatter.string(from: availability.date)
        self.is_available = availability.isAvailable
        self.start_time = availability.startTime != nil ? timeFormatter.string(from: availability.startTime!) : nil
        self.end_time = availability.endTime != nil ? timeFormatter.string(from: availability.endTime!) : nil
        self.overtime = availability.overtime
        self.created_at = ISO8601DateFormatter().string(from: availability.createdAt)
        self.updated_at = ISO8601DateFormatter().string(from: availability.updatedAt)
    }
}

struct AvailabilityUpdate: Codable {
    let is_available: Bool?
    let start_time: String?
    let end_time: String?
    let overtime: Bool?
    let updated_at: String?
    
    init(
        isAvailable: Bool? = nil,
        startTime: Date? = nil,
        endTime: Date? = nil,
        overtime: Bool? = nil
    ) {
        self.is_available = isAvailable
        
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"
        timeFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        
        self.start_time = startTime != nil ? timeFormatter.string(from: startTime!) : nil
        self.end_time = endTime != nil ? timeFormatter.string(from: endTime!) : nil
        self.overtime = overtime
        self.updated_at = ISO8601DateFormatter().string(from: Date())
    }
} 