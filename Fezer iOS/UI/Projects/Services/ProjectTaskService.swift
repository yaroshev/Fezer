import Foundation
import Supabase
import UIKit

class ProjectTaskService {
    static let shared = ProjectTaskService()
    
    // All project_task* tables are under the "api" schema
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    
    private init() {}
    
    // MARK: - Project Task Photos
    
    /// Upload a task photo and create database record
    func createTaskPhoto(projectId: UUID, title: String, description: String?, image: UIImage, uploadedBy: UUID) async throws -> ProjectTaskPhoto {
        print("ProjectTaskService: Creating task photo for project: \(projectId)")
        
        // First upload the image
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw ProjectTaskError.invalidImage
        }
        
        let photoId = UUID()
        let path = "project_tasks/\(projectId.uuidString)/\(photoId.uuidString).jpg"
        
        do {
            // Upload image to storage
            let storage = SupabaseService.shared.supabaseClient.storage
            let _ = try await storage
                .from("photos")
                .upload(path, data: imageData, options: FileOptions(
                    cacheControl: StorageCacheControl.immutableOneYear,
                    contentType: "image/jpeg",
                    upsert: false
                ))
            
            // Get public URL
            let publicURL = try storage
                .from("photos")
                .getPublicURL(path: path)
            
            print("✅ Image uploaded successfully: \(publicURL.absoluteString)")
            
            // Create the task photo record
            let taskPhoto = ProjectTaskPhoto(
                id: photoId,
                projectId: projectId,
                title: title,
                description: description,
                photoUrl: publicURL.absoluteString,
                uploadedBy: uploadedBy
            )
            
            let insertData = ProjectTaskPhotoInsert(from: taskPhoto)
            
            let _ = try await supabase
                .from("project_task_photos")
                .insert(insertData)
                .execute()
            
            print("✅ Task photo created successfully")
            return taskPhoto
            
        } catch {
            print("❌ Error creating task photo: \(error)")
            throw ProjectTaskError.uploadFailed(error.localizedDescription)
        }
    }
    
    /// Fetch task photos for a project
    func fetchTaskPhotos(for projectId: UUID) async throws -> [ProjectTaskPhoto] {
        print("ProjectTaskService: Fetching task photos for project: \(projectId)")
        
        do {
            let response = try await supabase
                .from("project_task_photos")
                .select("*")
                .eq("project_id", value: projectId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            
            let photoResponses = try JSONDecoder().decode([ProjectTaskPhotoResponse].self, from: response.data)
            let photos = photoResponses.compactMap { ProjectTaskPhoto.fromResponse($0) }
            
            print("✅ Fetched \(photos.count) task photos")
            return photos
            
        } catch {
            print("❌ Error fetching task photos: \(error)")
            throw ProjectTaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Delete a task photo
    func deleteTaskPhoto(id: UUID) async throws {
        print("ProjectTaskService: Deleting task photo: \(id)")
        
        do {
            // First delete all tasks associated with this photo
            let _ = try await supabase
                .from("tasks")
                .delete()
                .eq("task_photo_id", value: id.uuidString)
                .execute()
            
            // Then delete the photo record
            let _ = try await supabase
                .from("project_task_photos")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            
            print("✅ Task photo deleted successfully")
            
        } catch {
            print("❌ Error deleting task photo: \(error)")
            throw ProjectTaskError.deleteFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Project Tasks
    
    /// Create a new task on a photo
    func createTask(_ task: ProjectTask) async throws -> ProjectTask {
        print("ProjectTaskService: Creating task: \(task.title)")
        
        do {
            let insertData = ProjectTaskInsert(from: task)
            
            let _ = try await supabase
                .from("tasks")
                .insert(insertData)
                .execute()
            
            print("✅ Task created successfully")
            return task
            
        } catch {
            print("❌ Error creating task: \(error)")
            throw ProjectTaskError.createFailed(error.localizedDescription)
        }
    }
    
    /// Fetch tasks for a project
    func fetchTasks(for projectId: UUID, status: TaskStatus? = nil) async throws -> [ProjectTask] {
        print("ProjectTaskService: Fetching tasks for project: \(projectId)")
        
        do {
            var query = supabase
                .from("tasks")
                .select("*")
                .eq("project_id", value: projectId.uuidString)
            
            if let status = status {
                query = query.eq("status", value: status.rawValue)
            }
            
            let response = try await query
                .order("created_at", ascending: false)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([ProjectTaskResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { ProjectTask.fromResponse($0) }
            
            print("✅ Fetched \(tasks.count) tasks")
            return tasks
            
        } catch {
            print("❌ Error fetching tasks: \(error)")
            throw ProjectTaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch tasks for a specific photo
    func fetchTasks(for photoId: UUID) async throws -> [ProjectTask] {
        print("ProjectTaskService: Fetching tasks for photo: \(photoId)")
        
        do {
            let response = try await supabase
                .from("tasks")
                .select("*")
                .eq("task_photo_id", value: photoId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([ProjectTaskResponse].self, from: response.data)
            let tasks = taskResponses.compactMap { ProjectTask.fromResponse($0) }
            
            print("✅ Fetched \(tasks.count) tasks for photo")
            return tasks
            
        } catch {
            print("❌ Error fetching tasks for photo: \(error)")
            throw ProjectTaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Update a task
    func updateTask(_ task: ProjectTask) async throws -> ProjectTask {
        print("ProjectTaskService: Updating task: \(task.id)")
        
        do {
            let updateData = ProjectTaskUpdate(
                title: task.title,
                description: task.description,
                priority: task.priority,
                status: task.status,
                assignedTo: task.assignedTo,
                dueDate: task.dueDate,
                completedAt: task.status == .completed ? Date() : nil
            )
            
            let _ = try await supabase
                .from("tasks")
                .update(updateData)
                .eq("id", value: task.id.uuidString)
                .execute()
            
            print("✅ Task updated successfully")
            return task
            
        } catch {
            print("❌ Error updating task: \(error)")
            throw ProjectTaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Delete a task
    func deleteTask(id: UUID) async throws {
        print("ProjectTaskService: Deleting task: \(id)")
        
        do {
            // First delete all task updates
            let _ = try await supabase
                .from("task_updates")
                .delete()
                .eq("task_id", value: id.uuidString)
                .execute()
            
            // Then delete the task
            let _ = try await supabase
                .from("tasks")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            
            print("✅ Task deleted successfully")
            
        } catch {
            print("❌ Error deleting task: \(error)")
            throw ProjectTaskError.deleteFailed(error.localizedDescription)
        }
    }
    
    /// Assign task to user
    func assignTask(taskId: UUID, to userId: UUID) async throws {
        print("ProjectTaskService: Assigning task \(taskId) to user \(userId)")
        
        do {
            let updateData = ProjectTaskUpdate(
                                        status: .active, assignedTo: userId
            )
            
            let _ = try await supabase
                .from("tasks")
                .update(updateData)
                .eq("id", value: taskId.uuidString)
                .execute()
            
            print("✅ Task assigned successfully")
            
        } catch {
            print("❌ Error assigning task: \(error)")
            throw ProjectTaskError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Task Updates
    
    /// Add task update
    func addTaskUpdate(_ update: TaskUpdate) async throws -> TaskUpdate {
        print("ProjectTaskService: Adding task update: \(update.updateType.displayName)")
        
        do {
            let insertData = TaskUpdateInsert(from: update)
            
            let _ = try await supabase
                .from("task_updates")
                .insert(insertData)
                .execute()
            
            print("✅ Task update added successfully")
            return update
            
        } catch {
            print("❌ Error adding task update: \(error)")
            throw ProjectTaskError.updateFailed(error.localizedDescription)
        }
    }
    
    /// Fetch task updates
    func fetchTaskUpdates(for taskId: UUID) async throws -> [TaskUpdate] {
        print("ProjectTaskService: Fetching updates for task: \(taskId)")
        
        do {
            let response = try await supabase
                .from("task_updates")
                .select("*")
                .eq("task_id", value: taskId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            
            let updateResponses = try JSONDecoder().decode([TaskUpdateResponse].self, from: response.data)
            let updates = updateResponses.compactMap { TaskUpdate.fromResponse($0) }
            
            print("✅ Fetched \(updates.count) task updates")
            return updates
            
        } catch {
            print("❌ Error fetching task updates: \(error)")
            throw ProjectTaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Statistics
    
    /// Get task statistics for a project
    func getTaskStatistics(for projectId: UUID) async throws -> ProjectTaskStatistics {
        print("ProjectTaskService: Getting task statistics for project: \(projectId)")
        
        do {
            let response = try await supabase
                .from("tasks")
                .select("status")
                .eq("project_id", value: projectId.uuidString)
                .execute()
            
            let taskResponses = try JSONDecoder().decode([TaskStatusResponse].self, from: response.data)
            
            var upcoming = 0
            var active = 0
            var completed = 0
            var onHold = 0
            
            for task in taskResponses {
                switch task.status {
                case "upcoming":
                    upcoming += 1
                case "active":
                    active += 1
                case "completed":
                    completed += 1
                case "on_hold":
                    onHold += 1
                default:
                    break
                }
            }
            
            let statistics = ProjectTaskStatistics(
                total: taskResponses.count,
                upcoming: upcoming,
                active: active,
                completed: completed,
                onHold: onHold
            )
            
            print("✅ Task statistics: \(statistics)")
            return statistics
            
        } catch {
            print("❌ Error getting task statistics: \(error)")
            throw ProjectTaskError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Image Loading (from existing service)
    
    func loadImage(from urlString: String) async -> UIImage? {
        guard let url = URL(string: urlString) else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return UIImage(data: data)
        } catch {
            return nil
        }
    }
}

// MARK: - Supporting Models

struct ProjectTaskStatistics {
    let total: Int
    let upcoming: Int
    let active: Int
    let completed: Int
    let onHold: Int
    
    var completionPercentage: Double {
        guard total > 0 else { return 0.0 }
        return Double(completed) / Double(total) * 100.0
    }
}

struct TaskStatusResponse: Codable {
    let status: String
}

// MARK: - Error Handling

enum ProjectTaskError: LocalizedError {
    case invalidImage
    case uploadFailed(String)
    case fetchFailed(String)
    case createFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case taskNotFound
    case invalidData
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Invalid image provided"
        case .uploadFailed(let message):
            return "Upload failed: \(message)"
        case .fetchFailed(let message):
            return "Fetch failed: \(message)"
        case .createFailed(let message):
            return "Create failed: \(message)"
        case .updateFailed(let message):
            return "Update failed: \(message)"
        case .deleteFailed(let message):
            return "Delete failed: \(message)"
        case .taskNotFound:
            return "Task not found"
        case .invalidData:
            return "Invalid data provided"
        case .networkError:
            return "Network error. Please check your connection and try again."
        }
    }
} 
