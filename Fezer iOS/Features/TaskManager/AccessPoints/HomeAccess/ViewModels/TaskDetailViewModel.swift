import Foundation
import SwiftUI
import Combine

// MARK: - Home Access: Task Detail ViewModel
/// ViewModel for TaskDetailSheet - Contains only task detail business logic
@MainActor
class TaskDetailViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var taskUpdates: [FezerTaskUpdate] = []
    @Published var checklistItems: [TaskChecklistItem] = []
    @Published var taskAttachments: [TaskAttachment] = []
    
    // MARK: - New Social Media Properties
    @Published var newCommentText = ""
    @Published var isSubmittingComment = false
    
    // MARK: - Attachments
    struct NewAttachment {
        let data: Data
        let fileName: String
        let fileType: String // MIME type
    }
    @Published var attachments: [NewAttachment] = []
    
    // User cache for performance (now stores User)
    private var userCache: [UUID: User] = [:]
    
    // MARK: - Task Detail Data Loading
    func loadTaskData(for task: TaskDetailed) async {
        isLoading = true
        errorMessage = nil
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadTaskUpdates(for: task) }
            group.addTask { await self.loadChecklistItems(for: task) }
            group.addTask { await self.loadTaskAttachments(for: task) }
        }
        
        isLoading = false
    }
    
    func loadTaskUpdates(for task: TaskDetailed) async {
        do {
            let updates = try await taskService.fetchTaskUpdates(for: task.id)
            taskUpdates = updates.sorted { $0.createdAt > $1.createdAt }
        } catch {
            print("❌ TaskDetailViewModel: Error loading task updates: \(error)")
            handleError(error, context: "loading task updates")
        }
    }
    
    private func loadChecklistItems(for task: TaskDetailed) async {
        do {
            let items = try await taskService.fetchChecklistItems(for: task.id)
            checklistItems = items
        } catch {
            print("❌ TaskDetailViewModel: Error loading checklist items: \(error)")
            handleError(error, context: "loading checklist items")
        }
    }
    
    private func loadTaskAttachments(for task: TaskDetailed) async {
        do {
            let attachments = try await taskService.fetchTaskAttachments(for: task.id)
            taskAttachments = attachments.sorted { $0.createdAt > $1.createdAt }
        } catch {
            print("❌ TaskDetailViewModel: Error loading task attachments: \(error)")
            handleError(error, context: "loading task attachments")
        }
    }
    
    // MARK: - Task Actions
    func deleteTask(_ task: TaskDetailed) async {
        do {
            try await taskService.deleteTask(id: task.id)
            print("✅ TaskDetailViewModel: Task deleted successfully")
        } catch {
            print("❌ TaskDetailViewModel: Error deleting task: \(error)")
            handleError(error, context: "deleting task")
        }
    }
    
    // MARK: - Permission Checks
    func canEditTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        // User can edit if they created the task or are assigned to it
        return task.createdBy == currentUser.id || 
               task.assignedTo == currentUser.id ||
               currentUser.role == .admin ||
               currentUser.role == .developer
    }
    
    func canCompleteTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        // User can complete if they are assigned to the task or are admin
        return task.assignedTo == currentUser.id || 
               currentUser.role == .admin ||
               currentUser.role == .developer
    }
    
    func canManageTask(_ task: TaskDetailed) -> Bool {
        guard let currentUser = authManager.currentUser else { return false }
        
        // Only task creator or admin can delete
        return task.createdBy == currentUser.id || 
               currentUser.role == .admin ||
               currentUser.role == .developer
    }
    
    // MARK: - Formatting Helpers
    func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    func formattedDueDate(_ date: Date, isOverdue: Bool) -> String {
        let formatted = formattedDate(date)
        return isOverdue ? "⚠️ \(formatted)" : formatted
    }
    
    // MARK: - Error Handling
    func clearError() {
        errorMessage = nil
    }
    
    private func handleError(_ error: Error, context: String) {
        let message = "Error \(context): \(error.localizedDescription)"
        if errorMessage == nil {
            errorMessage = message
        }
    }
    
    // MARK: - User Information Methods
    var currentUserInitials: String {
        guard let currentUser = authManager.currentUser else { return "?" }
        return getUserInitials(currentUser.id)
    }
    
    func fetchUserIfNeeded(userId: UUID) async -> User? {
        if let cached = userCache[userId] { return cached }
        do {
            let user = try await ProfileService.shared.fetchUserProfile(userId: userId)
            userCache[userId] = user
            return user
        } catch {
            print("TaskDetailViewModel: Failed to fetch user for id \(userId): \(error)")
            return nil
        }
    }
    
    func getUserInitials(_ userId: UUID) -> String {
        if let cached = userCache[userId] {
            let first = cached.firstName?.first.map { String($0) } ?? ""
            let last = cached.lastName?.first.map { String($0) } ?? ""
            return (first + last).uppercased().isEmpty ? "?" : (first + last).uppercased()
        }
        return "?"
    }
    
    func getUserName(_ userId: UUID) -> String {
        if let cached = userCache[userId] {
            return cached.displayName
        }
        return "Team Member"
    }
    
    func getUserAvatarUrl(_ userId: UUID) -> String? {
        if let cached = userCache[userId] {
            return cached.fullAvatarUrl
        }
        return nil
    }
    
    private func generateInitialsFromId(_ userId: UUID) -> String {
        // Generate consistent initials based on UUID
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        let uuidString = userId.uuidString.replacingOccurrences(of: "-", with: "")
        let firstIndex = abs(uuidString.hash) % letters.count
        let secondIndex = abs(uuidString.dropFirst().hash) % letters.count
        
        let firstLetter = letters[letters.index(letters.startIndex, offsetBy: firstIndex)]
        let secondLetter = letters[letters.index(letters.startIndex, offsetBy: secondIndex)]
        
        return "\(firstLetter)\(secondLetter)"
    }
    
    // MARK: - Time Formatting
    func relativeTimeString(_ date: Date) -> String {
        let now = Date()
        let timeInterval = now.timeIntervalSince(date)
        
        if timeInterval < 60 {
            return "Just now"
        } else if timeInterval < 3600 {
            let minutes = Int(timeInterval / 60)
            return "\(minutes)m ago"
        } else if timeInterval < 86400 {
            let hours = Int(timeInterval / 3600)
            return "\(hours)h ago"
        } else if timeInterval < 604800 {
            let days = Int(timeInterval / 86400)
            return "\(days)d ago"
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
    }
    
    // MARK: - Inline Comment Methods
    func addComment(to task: TaskDetailed) async {
        guard !newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let currentUser = authManager.currentUser else { return }
        
        isSubmittingComment = true
        
        var firstPhotoURL: String? = nil
        do {
            // Handle attachments upload (if any)
            if !attachments.isEmpty {
                for (_, attachment) in attachments.enumerated() {
                    try await taskService.uploadTaskAttachment(
                        taskId: task.id,
                        fileData: attachment.data,
                        fileName: attachment.fileName,
                        fileType: attachment.fileType,
                        description: nil
                    )
                    // Generate public URL (assuming public bucket)
                    let path = "tasks/\(task.id.uuidString)/\(attachment.fileName)" // same logic as service
                    let fullURL = "https://YOUR_SUPABASE_PROJECT_URL/storage/v1/object/public/task-attachments/\(path)"
                    if firstPhotoURL == nil && attachment.fileType.starts(with: "image") {
                        firstPhotoURL = fullURL
                    }
                    // Additional logic: could create .photo update for each attachment
                }
            }
        } catch {
            print("❌ TaskDetailViewModel: Error uploading attachment: \(error)")
            handleError(error, context: "uploading attachment")
        }
        
        let taskUpdate = FezerTaskUpdate(
            taskId: task.id,
            updatedBy: currentUser.id,
            updateType: .comment,
            content: newCommentText.trimmingCharacters(in: .whitespacesAndNewlines),
            oldValue: nil,
            newValue: nil,
            photoUrl: firstPhotoURL,
            hoursLogged: nil
        )
        
        do {
            let createdUpdate = try await taskService.addTaskUpdate(taskUpdate)
            
            // Add to local array immediately for better UX
            taskUpdates.insert(createdUpdate, at: 0)
            
            // Clear input & attachments
            newCommentText = ""
            clearAttachments()
            
        } catch {
            print("❌ TaskDetailViewModel: Error adding comment: \(error)")
            handleError(error, context: "adding comment")
        }
        
        isSubmittingComment = false
    }
    
    func isCurrentUser(_ userId: UUID) -> Bool {
        return authManager.currentUser?.id == userId
    }
    
    func addAttachment(data: Data, fileName: String, fileType: String) {
        attachments.append(NewAttachment(data: data, fileName: fileName, fileType: fileType))
    }
    
    func clearAttachments() {
        attachments.removeAll()
    }
    
    // MARK: - Attachment Actions
    func downloadAttachment(_ attachment: TaskAttachment) {
        // Create the download URL for the attachment
        let downloadURL = getAttachmentURL(attachment)
        
        // Open the URL in the default browser/app
        if let url = downloadURL {
            DispatchQueue.main.async {
                UIApplication.shared.open(url)
            }
        }
    }
    
    func getAttachmentURL(_ attachment: TaskAttachment) -> URL? {
        // Construct the proper Supabase storage URL
        // Format: https://[project-id].supabase.co/storage/v1/object/public/[bucket]/[file-path]
        let baseURL = "https://bpnwodgubpmhhkpoygip.supabase.co"
        let fullURLString = "\(baseURL)/storage/v1/object/public/task-attachments/\(attachment.filePath)"
        return URL(string: fullURLString)
    }
} 