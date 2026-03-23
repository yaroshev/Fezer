import Foundation
import Supabase
import UIKit

// MARK: - Database Response Models
struct AttendanceResponse: Codable {
    let id: String
    let user_id: String
    let project_id: String
    let clock_in: String
    let clock_out: String?
    let photo_url: String?
    let clock_out_photo_url: String?
    let is_equipped: Bool
    let notes: String?
    let work_photos: [String]?
    let created_at: String
}

// MARK: - Database Insert/Update Models
struct AttendanceInsert: Codable {
    let id: String
    let user_id: String
    let project_id: String
    let clock_in: String
    let photo_url: String?
    let is_equipped: Bool
    let created_at: String
}

struct AttendanceUpdate: Codable {
    let clock_out: String?
    let clock_out_photo_url: String?
    let notes: String?
    let work_photos: [String]?
    let project_id: String?
    
    init(clockOut: String? = nil, clockOutPhotoUrl: String? = nil, notes: String? = nil, workPhotos: [String]? = nil, projectId: String? = nil) {
        self.clock_out = clockOut
        self.clock_out_photo_url = clockOutPhotoUrl
        self.notes = notes
        self.work_photos = workPhotos
        self.project_id = projectId
    }
}

class ClockInOutSupabaseService {
    static let shared = ClockInOutSupabaseService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private let projectService = ProjectSupabaseService.shared
    
    private init() {}
    
    // MARK: - Clock In Sessions
    func createClockInSession(_ session: ClockInSession) async throws {
        print("🔍 Creating clock in session: \(session.id)")
        print("🔍 User: \(session.userId), Project: \(session.projectId)")
        
        // Upload selfie image first if exists
        var photoUrl: String? = nil
        if let imageData = session.selfieImageData {
            print("🔍 Uploading selfie image...")
            do {
                photoUrl = try await uploadImage(imageData, path: "attendance/\(session.id)/clock_in_selfie.jpg")
                print("✅ Selfie uploaded: \(photoUrl ?? "nil")")
            } catch {
                print("⚠️ Photo upload failed, continuing without photo: \(error)")
                // Continue without photo rather than failing the entire clock-in
                photoUrl = nil
            }
        }
        
        // Create attendance record
        let attendanceData = AttendanceInsert(
            id: session.id.uuidString,
            user_id: session.userId.uuidString,
            project_id: session.projectId.uuidString,
            clock_in: ISO8601DateFormatter().string(from: session.clockInTime),
            photo_url: photoUrl,
            is_equipped: session.isEquipped,
            created_at: ISO8601DateFormatter().string(from: Date())
        )
        
        print("🔍 Inserting attendance record...")
        print("🔍 Attendance data: \(attendanceData)")
        
        do {
            let response = try await supabase
                .from("attendance")
                .insert(attendanceData)
                .execute()
            
            print("✅ Created attendance record successfully")
            print("✅ Response: \(String(data: response.data, encoding: .utf8) ?? "nil")")
        } catch {
            print("❌ Attendance record insertion failed: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error description: \(error.localizedDescription)")
            throw error
        }
    }
    
    func updateClockInSession(_ session: ClockInSession) async throws {
        print("🔍 Updating clock in session: \(session.id)")
        print("🔍 Session data: clockOutTime=\(session.clockOutTime?.description ?? "nil"), notes=\(session.notes ?? "nil")")
        
        // Upload clock out selfie if exists
        var clockOutPhotoUrl: String? = nil
        if let clockOutImageData = session.clockOutSelfieData {
            print("🔍 Uploading clock-out selfie...")
            do {
                clockOutPhotoUrl = try await uploadImage(clockOutImageData, path: "attendance/\(session.id)/clock_out_selfie.jpg")
                print("✅ Clock-out selfie uploaded: \(clockOutPhotoUrl ?? "nil")")
            } catch {
                print("⚠️ Clock-out photo upload failed, continuing without photo: \(error)")
                clockOutPhotoUrl = nil
            }
        }
        
        // Upload work photos if any
        var workPhotosArray: [String]? = nil
        if !session.workPhotos.isEmpty {
            print("🔍 Uploading \(session.workPhotos.count) work photos...")
            var workPhotoUrls: [String] = []
            for (index, photoData) in session.workPhotos.enumerated() {
                do {
                    let photoUrl = try await uploadImage(photoData, path: "attendance/\(session.id)/work_photo_\(index).jpg")
                    workPhotoUrls.append(photoUrl)
                    print("✅ Work photo \(index) uploaded: \(photoUrl)")
                } catch {
                    print("⚠️ Work photo \(index) upload failed: \(error)")
                }
            }
            workPhotosArray = workPhotoUrls.isEmpty ? nil : workPhotoUrls
            print("🔍 Work photos array: \(workPhotosArray?.description ?? "nil")")
        }
        
        // Create update data
        let updateData = AttendanceUpdate(
            clockOut: session.clockOutTime.map { ISO8601DateFormatter().string(from: $0) },
            clockOutPhotoUrl: clockOutPhotoUrl,
            notes: session.notes,
            workPhotos: workPhotosArray,
            projectId: nil // Remove project_id update since it's not needed for clock-out
        )
        
        print("🔍 Update data: \(updateData)")
        print("🔍 Executing UPDATE query...")
        
        do {
            let response = try await supabase
                .from("attendance")
                .update(updateData)
                .eq("id", value: session.id.uuidString)
                .execute()
            
            print("✅ Updated attendance record successfully")
            print("✅ Response: \(String(data: response.data, encoding: .utf8) ?? "nil")")
        } catch {
            print("❌ Attendance record update failed: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error description: \(error.localizedDescription)")
            throw error
        }
    }
    
    func fetchUserSessions(userId: UUID) async throws -> [ClockInSession] {
        print("🔍 Fetching sessions for user: \(userId)")
        print("🔍 User ID string: \(userId.uuidString)")
        
        // Helper function to parse dates flexibly
        func parseDate(_ dateString: String) -> Date? {
            // Try ISO8601 with timezone first
            if let date = ISO8601DateFormatter().date(from: dateString) {
                return date
            }
            
            // Try without timezone - assume UTC since database stores UTC
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            formatter.timeZone = TimeZone(abbreviation: "UTC")
            return formatter.date(from: dateString)
        }
        
        do {
            let response = try await supabase
                .from("attendance")
                .select("*")
                .eq("user_id", value: userId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            
            print("🔍 Query executed successfully")
            print("🔍 Response status: \(response.status)")
            print("🔍 Response data size: \(response.data.count) bytes")
            print("🔍 Raw response: \(String(data: response.data, encoding: .utf8) ?? "nil")")
            
            guard let attendanceRecords = try? JSONDecoder().decode([AttendanceResponse].self, from: response.data) else {
                print("❌ Failed to decode attendance records")
                print("❌ Raw data: \(String(data: response.data, encoding: .utf8) ?? "nil")")
                return []
            }
            
            print("🔍 Found \(attendanceRecords.count) records")
            
            var sessions: [ClockInSession] = []
            
            for record in attendanceRecords {
                print("🔍 Record: \(record.id), clock_out: \(record.clock_out ?? "NULL")")
                
                guard 
                    let id = UUID(uuidString: record.id.uppercased()),
                    let userId = UUID(uuidString: record.user_id.uppercased()),
                    let projectId = UUID(uuidString: record.project_id.uppercased()),
                    let clockInTime = parseDate(record.clock_in)
                else {
                    print("❌ Failed to parse record: \(record.id)")
                    continue
                }
                
                let clockOutTime = record.clock_out.flatMap { parseDate($0) }
                
                let session = ClockInSession(
                    id: id,
                    userId: userId,
                    projectId: projectId,
                    clockInTime: clockInTime,
                    clockOutTime: clockOutTime,
                    selfieImageData: nil,
                    clockOutSelfieData: nil,
                    isEquipped: record.is_equipped,
                    notes: record.notes,
                    workPhotos: [],
                    selfiePhotoUrl: record.photo_url,
                    clockOutPhotoUrl: record.clock_out_photo_url,
                    workPhotoUrls: record.work_photos
                )
                
                print("🔍 Session \(record.id): isActive=\(session.isActive)")
                sessions.append(session)
            }
            
            let activeCount = sessions.filter { $0.isActive }.count
            print("🔍 Total: \(sessions.count), Active: \(activeCount)")
            
            return sessions
        } catch {
            print("❌ Database query failed: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error description: \(error.localizedDescription)")
            throw error
        }
    }

    /// Fetch active (clocked-in) sessions for multiple users. Returns map of userId -> active session.
    func fetchActiveSessionsForUsers(userIds: [UUID]) async throws -> [UUID: ClockInSession] {
        guard !userIds.isEmpty else { return [:] }
        var result: [UUID: ClockInSession] = [:]
        await withTaskGroup(of: (UUID, ClockInSession?).self) { group in
            for userId in userIds {
                group.addTask {
                    do {
                        let sessions = try await self.fetchUserSessions(userId: userId)
                        let active = sessions.first { $0.isActive }
                        return (userId, active)
                    } catch {
                        return (userId, nil)
                    }
                }
            }
            for await (userId, session) in group {
                if let session { result[userId] = session }
            }
        }
        return result
    }
    
    // MARK: - Projects (Delegated to ProjectSupabaseService)
    func fetchProjects() async throws -> [Project] {
        return try await projectService.fetchProjects(includeInactive: false)
    }
    
    // MARK: - Image Upload
    private func uploadImage(_ imageData: Data, path: String) async throws -> String {
        print("🔍 Uploading image to: \(path)")
        print("🔍 Image data size: \(imageData.count) bytes")
        
        do {
            let _ = try await supabase.storage
                .from("photos")
                .upload(path, data: imageData, options: FileOptions(
                    contentType: "image/jpeg",
                    upsert: true  // This will overwrite existing files
                ))
            
            print("✅ Image uploaded successfully")
            
            // Get public URL
            let publicURL = try supabase.storage
                .from("photos")
                .getPublicURL(path: path)
            
            print("✅ Got public URL: \(publicURL.absoluteString)")
            return publicURL.absoluteString
        } catch {
            print("❌ Image upload failed: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error description: \(error.localizedDescription)")
            
            // Try to provide more specific error information
            if let storageError = error as? StorageError {
                print("❌ Storage error details: \(storageError)")
            }
            
            throw error
        }
    }
    
    // MARK: - Photo Loading
    func loadImage(from urlString: String) async -> UIImage? {
        print("🔍 Loading image from URL: \(urlString)")
        
        // Extract the path from the full URL
        // URL format: https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/...
        guard let url = URL(string: urlString) else {
            print("❌ Invalid URL: \(urlString)")
            return nil
        }
        
        // Extract path after "/storage/v1/object/public/photos/"
        let pathComponents = url.pathComponents
        if let photosIndex = pathComponents.firstIndex(of: "photos"),
           photosIndex + 1 < pathComponents.count {
            let pathAfterPhotos = Array(pathComponents[(photosIndex + 1)...])
            let path = pathAfterPhotos.joined(separator: "/")
            print("🔍 Extracted path: \(path)")
            
            do {
                // Use Supabase storage client to download with authentication
                let data = try await supabase.storage
                    .from("photos")
                    .download(path: path)
                
                let image = UIImage(data: data)
                print("✅ Successfully loaded authenticated image from: \(path)")
                return image
            } catch {
                print("❌ Failed to load authenticated image from \(path): \(error)")
            }
        } else {
            print("❌ Could not extract path from URL: \(urlString)")
        }
        
        // Fallback to direct URL download (for public access)
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse {
                print("🔍 HTTP Response status: \(httpResponse.statusCode)")
                if httpResponse.statusCode != 200 {
                    print("❌ HTTP error: \(httpResponse.statusCode)")
                    return nil
                }
            }
            
            let image = UIImage(data: data)
            print("✅ Loaded image via direct URL from: \(urlString)")
            return image
        } catch {
            print("❌ Failed to load image via direct URL from \(urlString): \(error)")
            return nil
        }
    }
    
    func loadImages(from urls: [String]) async -> [UIImage] {
        print("🔍 Loading \(urls.count) images concurrently...")
        
        // Use TaskGroup for concurrent loading
        return await withTaskGroup(of: UIImage?.self) { group in
            var images: [UIImage] = []
            
            // Add tasks for each URL
            for (index, url) in urls.enumerated() {
                group.addTask {
                    print("🔍 Starting load task \(index) for: \(url)")
                    let image = await self.loadImage(from: url)
                    if image != nil {
                        print("✅ Task \(index) completed successfully")
                    } else {
                        print("❌ Task \(index) failed")
                    }
                    return image
                }
            }
            
            // Collect results
            for await result in group {
                if let image = result {
                    images.append(image)
                }
            }
            
            print("🔍 Loaded \(images.count) out of \(urls.count) images")
            return images
        }
    }
} 
