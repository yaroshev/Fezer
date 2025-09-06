import Foundation
import SwiftUI
import UIKit

@MainActor
class ProjectTaskManager: ObservableObject {
    static let shared = ProjectTaskManager()
    
    // Published state
    @Published var taskPhotos: [ProjectTaskPhoto] = []
    @Published var tasks: [ProjectTask] = []
    @Published var taskStatistics: ProjectTaskStatistics?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingError = false
    
    // UI state
    @Published var selectedPhoto: ProjectTaskPhoto?
    @Published var showingTaskPhotoUpload = false
    @Published var showingTaskCreation = false
    @Published var showingTaskDetail: ProjectTask?
    
    private let taskService = ProjectTaskService.shared
    private let authManager = AuthManager.shared
    
    private init() {}
    
    // MARK: - Task Photo Management
    
    /// Load task photos for a project
    func loadTaskPhotos(for projectId: UUID) async {
        print("🔍 ProjectTaskManager: Loading task photos for project: \(projectId)")
        isLoading = true
        errorMessage = nil
        
        do {
            let photos = try await taskService.fetchTaskPhotos(for: projectId)
            taskPhotos = photos
            print("✅ ProjectTaskManager: Loaded \(photos.count) task photos")
        } catch {
            print("❌ ProjectTaskManager: Error loading task photos: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
    }
    
    /// Upload a new task photo
    func uploadTaskPhoto(for projectId: UUID, title: String, description: String?, image: UIImage) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        print("🔍 ProjectTaskManager: Uploading task photo: \(title)")
        isLoading = true
        errorMessage = nil
        
        do {
            let taskPhoto = try await taskService.createTaskPhoto(
                projectId: projectId,
                title: title,
                description: description,
                image: image,
                uploadedBy: currentUser.id
            )
            
            // Add to local array
            taskPhotos.insert(taskPhoto, at: 0)
            print("✅ ProjectTaskManager: Task photo uploaded successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error uploading task photo: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Delete a task photo
    func deleteTaskPhoto(_ photo: ProjectTaskPhoto) async -> Bool {
        print("🔍 ProjectTaskManager: Deleting task photo: \(photo.title)")
        isLoading = true
        errorMessage = nil
        
        do {
            try await taskService.deleteTaskPhoto(id: photo.id)
            
            // Remove from local array
            taskPhotos.removeAll { $0.id == photo.id }
            
            // Also remove any tasks for this photo
            tasks.removeAll { $0.taskPhotoId == photo.id }
            
            print("✅ ProjectTaskManager: Task photo deleted successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error deleting task photo: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    // MARK: - Task Management
    
    /// Load tasks for a project
    func loadTasks(for projectId: UUID, status: TaskStatus? = nil) async {
        print("🔍 ProjectTaskManager: Loading tasks for project: \(projectId)")
        isLoading = true
        errorMessage = nil
        
        do {
            let projectTasks = try await taskService.fetchTasks(for: projectId, status: status)
            tasks = projectTasks
            print("✅ ProjectTaskManager: Loaded \(projectTasks.count) tasks")
        } catch {
            print("❌ ProjectTaskManager: Error loading tasks: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
    }
    
    /// Load tasks for a specific photo
    func loadTasks(for photoId: UUID) async {
        print("🔍 ProjectTaskManager: Loading tasks for photo: \(photoId)")
        
        do {
            let photoTasks = try await taskService.fetchTasks(for: photoId)
            // Update tasks array with tasks for this photo
            tasks.removeAll { $0.taskPhotoId == photoId }
            tasks.append(contentsOf: photoTasks)
            print("✅ ProjectTaskManager: Loaded \(photoTasks.count) tasks for photo")
        } catch {
            print("❌ ProjectTaskManager: Error loading tasks for photo: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
    
    /// Create a new task
    func createTask(
        taskPhotoId: UUID,
        projectId: UUID,
        title: String,
        description: String,
        priority: TaskPriority,
        assignedTo: UUID?,
        dueDate: Date?,
        annotationX: Double,
        annotationY: Double
    ) async -> Bool {
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            showingError = true
            return false
        }
        
        print("🔍 ProjectTaskManager: Creating task: \(title)")
        isLoading = true
        errorMessage = nil
        
        do {
            let task = ProjectTask(
                taskPhotoId: taskPhotoId,
                projectId: projectId,
                title: title,
                description: description,
                priority: priority,
                assignedTo: assignedTo,
                dueDate: dueDate,
                annotationX: annotationX,
                annotationY: annotationY,
                createdBy: currentUser.id
            )
            
            let createdTask = try await taskService.createTask(task)
            
            // Add to local array
            tasks.insert(createdTask, at: 0)
            
            print("✅ ProjectTaskManager: Task created successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error creating task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Update a task
    func updateTask(_ task: ProjectTask) async -> Bool {
        print("🔍 ProjectTaskManager: Updating task: \(task.title)")
        isLoading = true
        errorMessage = nil
        
        do {
            let updatedTask = try await taskService.updateTask(task)
            
            // Update local array
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index] = updatedTask
            }
            
            print("✅ ProjectTaskManager: Task updated successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error updating task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Delete a task
    func deleteTask(_ task: ProjectTask) async -> Bool {
        print("🔍 ProjectTaskManager: Deleting task: \(task.title)")
        isLoading = true
        errorMessage = nil
        
        do {
            try await taskService.deleteTask(id: task.id)
            
            // Remove from local array
            tasks.removeAll { $0.id == task.id }
            
            print("✅ ProjectTaskManager: Task deleted successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error deleting task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Assign task to user
    func assignTask(_ task: ProjectTask, to userId: UUID) async -> Bool {
        print("🔍 ProjectTaskManager: Assigning task: \(task.title)")
        isLoading = true
        errorMessage = nil
        
        do {
            try await taskService.assignTask(taskId: task.id, to: userId)
            
            // Update local task
            if let index = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[index].assignedTo = userId
                tasks[index].status = .active
            }
            
            print("✅ ProjectTaskManager: Task assigned successfully")
            return true
            
        } catch {
            print("❌ ProjectTaskManager: Error assigning task: \(error)")
            errorMessage = error.localizedDescription
            showingError = true
            return false
        }
        
        isLoading = false
    }
    
    /// Mark task as completed
    func completeTask(_ task: ProjectTask) async -> Bool {
        var updatedTask = task
        updatedTask.status = .completed
        updatedTask.completedAt = Date()
        
        return await updateTask(updatedTask)
    }
    
    // MARK: - Statistics
    
    /// Load task statistics for a project
    func loadStatistics(for projectId: UUID) async {
        print("🔍 ProjectTaskManager: Loading statistics for project: \(projectId)")
        
        do {
            let statistics = try await taskService.getTaskStatistics(for: projectId)
            taskStatistics = statistics
            print("✅ ProjectTaskManager: Loaded task statistics")
        } catch {
            print("❌ ProjectTaskManager: Error loading statistics: \(error)")
            // Don't show error for statistics as it's not critical
        }
    }
    
    // MARK: - Computed Properties
    
    /// Get tasks for a specific photo
    func getTasks(for photoId: UUID) -> [ProjectTask] {
        return tasks.filter { $0.taskPhotoId == photoId }
    }
    
    /// Get active tasks (not completed)
    var activeTasks: [ProjectTask] {
        return tasks.filter { $0.status != .completed }
    }
    
    /// Get completed tasks
    var completedTasks: [ProjectTask] {
        return tasks.filter { $0.status == .completed }
    }
    
    /// Get overdue tasks
    var overdueTasks: [ProjectTask] {
        return tasks.filter { $0.isOverdue }
    }
    
    /// Get tasks by priority
    func getTasks(by priority: TaskPriority) -> [ProjectTask] {
        return tasks.filter { $0.priority == priority }
    }
    
    /// Get tasks by status
    func getTasks(by status: TaskStatus) -> [ProjectTask] {
        return tasks.filter { $0.status == status }
    }
    
    // MARK: - Utility Methods
    
    /// Clear error state
    func clearError() {
        errorMessage = nil
        showingError = false
    }
    
    /// Refresh all data for a project
    func refreshData(for projectId: UUID) async {
        await loadTaskPhotos(for: projectId)
        await loadTasks(for: projectId)
        await loadStatistics(for: projectId)
    }
    
    /// Get task photo by ID
    func getTaskPhoto(by id: UUID) -> ProjectTaskPhoto? {
        return taskPhotos.first { $0.id == id }
    }
    
    /// Get task by ID
    func getTask(by id: UUID) -> ProjectTask? {
        return tasks.first { $0.id == id }
    }
    
    /// Check if user can manage tasks (admin only for now)
    var canManageTasks: Bool {
        let role = authManager.currentUser?.role
        return role == .admin || role == .developer
    }
    
    /// Check if user can view tasks
    var canViewTasks: Bool {
        // For now, everyone can view tasks
        return authManager.currentUser != nil
    }
} 