import SwiftUI
import UIKit
import Foundation

@MainActor
class ClockInOutManager: ObservableObject {
    static let shared = ClockInOutManager()
    
    // State Management
    @Published var isClockedIn = false
    @Published var clockInTime: Date?
    @Published var currentProject: Project?
    @Published var isLoading = false
    @Published var error: ClockInOutError?
    
    // Flow Control
    @Published var showClockInFlow = false
    @Published var showClockInCamera = false
    @Published var showClockOutFlow = false
    @Published var showHistory = false
    @Published var showSwitchProject = false
    @Published var showToolReturnWarning = false
    
    // Current Session
    @Published var currentSession: ClockInSession?
    @Published var pendingClockInSelfie: UIImage?
    
    private let supabaseService = ClockInOutSupabaseService.shared
    private let userToolsService = UserToolsService.shared
    
    private init() {
        // Check for active session when manager is initialized
        Task {
            await checkForActiveSession()
        }
    }
    
    // MARK: - Session Recovery
    func checkForActiveSession() async {
        print("🔍 Checking for active session on app startup...")
        
        // Get current user from auth
        guard let currentUser = await getCurrentUser() else {
            print("❌ No authenticated user found")
            return
        }
        
        do {
            // Fetch user's sessions and look for active ones
            let sessions = try await supabaseService.fetchUserSessions(userId: currentUser.id)
            
            // Find the most recent active session (clock_out is nil)
            if let activeSession = sessions.first(where: { $0.isActive }) {
                print("✅ Found active session: \(activeSession.id)")
                print("🔍 Clock-in time: \(activeSession.clockInTime)")
                
                // Restore the session state
                await MainActor.run {
                    currentSession = activeSession
                    isClockedIn = true
                    clockInTime = activeSession.clockInTime
                    // Note: We'll need to fetch the project details separately
                    Task {
                        await loadProjectForSession(activeSession)
                    }
                }
            } else {
                print("ℹ️ No active session found")
                await MainActor.run {
                    currentSession = nil
                    isClockedIn = false
                    clockInTime = nil
                    currentProject = nil
                }
            }
        } catch {
            print("❌ Error checking for active session: \(error)")
        }
    }
    
    private func getCurrentUser() async -> User? {
        // Get the current authenticated user from AuthManager
        return await MainActor.run {
            AuthManager.shared.currentUser
        }
    }
    
    private func loadProjectForSession(_ session: ClockInSession) async {
        do {
            let projects = try await supabaseService.fetchProjects()
            if let project = projects.first(where: { $0.id == session.projectId }) {
                await MainActor.run {
                    currentProject = project
                }
                print("✅ Loaded project for active session: \(project.name)")
            }
        } catch {
            print("❌ Error loading project for session: \(error)")
        }
    }
    
    // MARK: - Public method to manually check for active session
    func refreshActiveSession() async {
        await checkForActiveSession()
    }
    
    // MARK: - Clock In Process
    func startClockInProcess() {
        // Present the clock-in flow; the camera is handled inside the flow view
        showClockInFlow = true
    }
    
    func processClockIn(user: User, selfieImage: UIImage, project: Project, isEquipped: Bool) async {
        isLoading = true
        error = nil
        
        do {
            let session = ClockInSession(
                id: UUID(),
                userId: user.id,
                projectId: project.id,
                clockInTime: Date(),
                clockOutTime: nil,
                selfieImageData: selfieImage.jpegData(compressionQuality: 0.8),
                isEquipped: isEquipped,
                notes: nil,
                workPhotos: [],
                selfiePhotoUrl: nil,
                clockOutPhotoUrl: nil,
                workPhotoUrls: nil
            )
            
            try await supabaseService.createClockInSession(session)
            
            // Update local state
            currentSession = session
            isClockedIn = true
            clockInTime = session.clockInTime
            currentProject = project
            showClockInFlow = false
            GamificationManager.shared.recordClockInOnTime()
            
        } catch {
            self.error = error as? ClockInOutError ?? .unknown
        }
        
        isLoading = false
    }
    
    // MARK: - Clock Out Process
    func startClockOutProcess() {
        // Check if user has assigned tools before allowing clock out
        Task {
            await checkForAssignedToolsBeforeClockOut()
        }
    }
    
    private func checkForAssignedToolsBeforeClockOut() async {
        guard await getCurrentUser() != nil else {
            error = .noActiveSession
            return
        }
        
        // Refresh user's assigned tools
        await userToolsService.refreshAssignedTools()
        
        if userToolsService.hasAssignedTools {
            // User has tools assigned, show warning
            showToolReturnWarning = true
        } else {
            // No tools assigned, proceed with clock out
            showClockOutFlow = true
        }
    }
    
    func processClockOut(selfieImage: UIImage, notes: String?, workPhotos: [UIImage]) async {
        print("🔍 Starting processClockOut")
        print("🔍 Current session: \(currentSession?.id.uuidString ?? "nil")")
        print("🔍 isClockedIn: \(isClockedIn)")
        
        guard var session = currentSession else {
            print("❌ No active session found for clock-out")
            error = .noActiveSession
            return
        }
        
        print("🔍 Found active session: \(session.id)")
        isLoading = true
        error = nil
        
        do {
            session.clockOutTime = Date()
            session.clockOutSelfieData = selfieImage.jpegData(compressionQuality: 0.8)
            session.notes = notes
            session.workPhotos = workPhotos.compactMap { $0.jpegData(compressionQuality: 0.8) }
            
            print("🔍 Updated session with clock-out data")
            print("🔍 Clock-out time: \(session.clockOutTime?.description ?? "nil")")
            print("🔍 Notes: \(session.notes ?? "nil")")
            print("🔍 Work photos count: \(session.workPhotos.count)")
            
            try await supabaseService.updateClockInSession(session)
            
            // Update local state
            isClockedIn = false
            clockInTime = nil
            currentProject = nil
            currentSession = nil
            showClockOutFlow = false
            
            print("✅ Clock-out completed successfully")
            
        } catch {
            print("❌ Clock-out failed: \(error)")
            self.error = error as? ClockInOutError ?? .unknown
        }
        
        isLoading = false
    }
    
    // MARK: - Project Management
    func fetchProjects() async -> [Project] {
        do {
            return try await supabaseService.fetchProjects()
        } catch {
            print("❌ Error fetching projects: \(error)")
            return []
        }
    }
    
    func fetchUserSessions(for userId: UUID) async -> [ClockInSession] {
        do {
            return try await supabaseService.fetchUserSessions(userId: userId)
        } catch {
            print("❌ Error fetching user sessions: \(error)")
            return []
        }
    }
    
    func switchProject(to project: Project) async {
        guard var session = currentSession else {
            error = .noActiveSession
            return
        }
        
        isLoading = true
        error = nil
        
        do {
            // Update the session's project ID
            session.projectId = project.id
            
            // Update the database record
            let updateData = AttendanceUpdate(projectId: project.id.uuidString)
            
            let _ = try await SupabaseService.shared.supabaseClient
                .from("attendance")
                .update(updateData)
                .eq("id", value: session.id.uuidString)
                .execute()
            
            // Update local state
            currentSession = session
            currentProject = project
            
            print("✅ Successfully switched to project: \(project.name)")
            
        } catch {
            print("❌ Error switching project: \(error)")
            self.error = error as? ClockInOutError ?? .unknown
        }
        
        isLoading = false
    }
}

enum ClockInOutError: Error, LocalizedError {
    case noActiveSession
    case invalidImage
    case networkError
    case databaseError
    case unknown
    case hasAssignedTools
    
    var errorDescription: String? {
        switch self {
        case .noActiveSession:
            return "No active clock-in session found"
        case .invalidImage:
            return "Invalid image provided"
        case .networkError:
            return "Network connection error"
        case .databaseError:
            return "Database error occurred"
        case .unknown:
            return "An unknown error occurred"
        case .hasAssignedTools:
            return "You have tools assigned to you. Please return them before clocking out."
        }
    }
} 