import Foundation

struct ClockInSession: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    var projectId: UUID
    let clockInTime: Date
    var clockOutTime: Date?
    var selfieImageData: Data?
    var clockOutSelfieData: Data?
    let isEquipped: Bool
    var notes: String?
    var workPhotos: [Data] // Local photo data for new photos
    
    // URLs from database
    var selfiePhotoUrl: String?
    var clockOutPhotoUrl: String?
    var workPhotoUrls: [String]? // URLs of stored work photos
    
    // Computed properties
    var duration: TimeInterval? {
        guard let clockOutTime = clockOutTime else { return nil }
        return clockOutTime.timeIntervalSince(clockInTime)
    }
    
    var isActive: Bool {
        return clockOutTime == nil
    }
    
    var formattedDuration: String {
        guard let duration = duration else { return "Active" }
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        return String(format: "%02d:%02d", hours, minutes)
    }
    
    // Helper to check if session has any photos
    var hasPhotos: Bool {
        return !workPhotos.isEmpty || 
               !(workPhotoUrls?.isEmpty ?? true) ||
               selfiePhotoUrl != nil ||
               clockOutPhotoUrl != nil
    }
} 