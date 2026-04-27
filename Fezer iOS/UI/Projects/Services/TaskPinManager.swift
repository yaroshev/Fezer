import Foundation
import SwiftUI
import Combine

// MARK: - Task Pin Manager
/// Manages task pins integration with coordinate system and document rendering
@MainActor
final class TaskPinManager: ObservableObject {
    static let shared = TaskPinManager()
    
    // MARK: - Published State
    @Published var taskPins: [TaskPin] = []
    @Published var pinClusters: [PinCluster] = []
    @Published var selectedPinId: UUID?
    @Published var isLoading = false
    @Published var showPinCreationMode = false
    @Published var pendingPinLocation: CGPoint?
    
    // MARK: - Dependencies
    private let coordinateManager = ProjectCoordinateManager.shared
    private let taskService = ProjectTaskService.shared
    
    // MARK: - Caching
    private var taskPinsCache: [UUID: [TaskPin]] = [:] // [ProjectId: [TaskPin]]
    private var pinPositionsCache: [UUID: CGPoint] = [:] // [TaskId: ProjectCoordinate]
    
    private init() {}
    
    // MARK: - Task Pin Loading
    
    /// Load task pins for a project (optionally filtered by layerId)
    func loadTaskPins(for projectId: UUID, layerId: UUID? = nil) async {
        print("🔍 TaskPinManager: Starting to load task pins for project: \(projectId), layerId: \(layerId?.uuidString ?? "all")")
        isLoading = true
        
        // Check cache first
        if let cachedPins = taskPinsCache[projectId] {
            print("📦 TaskPinManager: Using cached pins - \(cachedPins.count) pins found")
            // Filter by layerId if provided
            if let layerId = layerId {
                taskPins = cachedPins.filter { $0.task.layerId == layerId }
                print("🔍 TaskPinManager: Filtered to \(taskPins.count) pins for layer \(layerId)")
            } else {
                taskPins = cachedPins
            }
            isLoading = false
            return
        }
        
        do {
            print("🌐 TaskPinManager: Fetching tasks from server...")
            // Load all project tasks
            let allTasks = try await taskService.fetchTasks(for: projectId, status: nil)
            print("✅ TaskPinManager: Fetched \(allTasks.count) tasks from server")
            
            // Filter by layerId if provided
            let tasks: [ProjectTask]
            if let layerId = layerId {
                tasks = allTasks.filter { $0.layerId == layerId }
            } else {
                tasks = allTasks
            }
            print("🔍 TaskPinManager: Using \(tasks.count) tasks after layer filtering")
            
            // Debug: Print all task details
            for (index, task) in tasks.enumerated() {
                print("📌 Task \(index + 1): '\(task.title)'")
                print("   - ID: \(task.id)")
                print("   - Coordinates: (\(task.annotationX), \(task.annotationY))")
                print("   - Status: \(task.status)")
                print("   - Priority: \(task.priority)")
                print("   - Project ID: \(task.projectId)")
                print("   - Task Photo ID: \(task.taskPhotoId?.uuidString ?? "nil")")
                print("   - Layer ID: \(task.layerId?.uuidString ?? "nil")")
            }
            
            // Convert tasks to pins with project coordinates
            let pins = tasks.compactMap { task -> TaskPin? in
                // Convert task coordinates to project coordinates
                let projectCoord = CGPoint(x: task.annotationX, y: task.annotationY)
                
                print("🎯 Creating pin for task '\(task.title)' at coordinates: \(projectCoord)")
                print("   - Database coordinates: (\(task.annotationX), \(task.annotationY))")
                print("   - Converted to CGPoint: \(projectCoord)")
                
                return TaskPin(
                    task: task,
                    projectCoordinate: projectCoord,
                    isSelected: task.id == selectedPinId
                )
            }
            
            print("🎯 TaskPinManager: Created \(pins.count) pins from \(tasks.count) tasks")
            
            taskPins = pins
            
            // Cache all pins (not just filtered ones) for future layer switches
            let allPins = allTasks.compactMap { task -> TaskPin? in
                let projectCoord = CGPoint(x: task.annotationX, y: task.annotationY)
                return TaskPin(
                    task: task,
                    projectCoordinate: projectCoord,
                    isSelected: task.id == selectedPinId
                )
            }
            taskPinsCache[projectId] = allPins
            
            // Cache pin positions for quick lookup
            for pin in pins {
                pinPositionsCache[pin.taskId] = pin.projectCoordinate
                print("💾 Cached pin position for task '\(pin.task.title)': \(pin.projectCoordinate)")
            }
            
            print("✅ TaskPinManager: Successfully loaded and cached \(pins.count) task pins")
            
        } catch {
            print("❌ TaskPinManager: Error loading task pins: \(error)")
            print("❌ TaskPinManager: Error details: \(error.localizedDescription)")
        }
        
        isLoading = false
        print("🏁 TaskPinManager: Finished loading task pins. Final count: \(taskPins.count)")
    }
    
    // MARK: - Pin Selection
    
    /// Select a pin
    func selectPin(withId pinId: UUID) {
        selectedPinId = pinId
        
        // Update pin selection state
        taskPins = taskPins.map { pin in
            TaskPin(
                task: pin.task,
                projectCoordinate: pin.projectCoordinate,
                isSelected: pin.taskId == pinId
            )
        }
        
        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
        impactFeedback.impactOccurred()
    }
    
    /// Deselect current pin
    func deselectPin() {
        selectedPinId = nil
        
        // Update pin selection state
        taskPins = taskPins.map { pin in
            TaskPin(
                task: pin.task,
                projectCoordinate: pin.projectCoordinate,
                isSelected: false
            )
        }
    }
    
    /// Get selected pin
    var selectedPin: TaskPin? {
        return taskPins.first { $0.isSelected }
    }
    
    // MARK: - Pin Creation
    
    /// Enter pin creation mode
    func enterPinCreationMode() {
        showPinCreationMode = true
        pendingPinLocation = nil
        
        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .light)
        impactFeedback.impactOccurred()
    }
    
    /// Exit pin creation mode
    func exitPinCreationMode() {
        showPinCreationMode = false
        pendingPinLocation = nil
    }
    
    /// Get pin by task ID
    func getPin(for taskId: UUID) -> TaskPin? {
        return taskPins.first { $0.taskId == taskId }
    }
    
    /// Get pins by priority
    func getPins(by priority: TaskPriority) -> [TaskPin] {
        return taskPins.filter { $0.task.priority == priority }
    }
    
    /// Get overdue pins
    var overduePins: [TaskPin] {
        return taskPins.filter { $0.task.isOverdue }
    }
    
    /// Get completed pins
    var completedPins: [TaskPin] {
        return taskPins.filter { $0.task.status == .completed }
    }
    
    /// Get active pins
    var activePins: [TaskPin] {
        return taskPins.filter { $0.task.status == .active }
    }
    
    /// Create a new task pin and add it to the project
    func createTaskPin(
        at location: CGPoint,
        layerId: UUID,
        projectId: UUID,
        title: String,
        description: String,
        priority: TaskPriority,
        assignedTo: UUID?,
        dueDate: Date?,
        estimatedHours: Double?
    ) async throws {
        print("🆕 TaskPinManager.createTaskPin: Starting creation")
        print("   - Location: \(location)")
        print("   - Location type: normalized (0-1) coordinates")
        print("   - Layer ID: \(layerId)")
        print("   - Project ID: \(projectId)")
        print("   - Title: '\(title)'")
        
        guard let currentUserId = AuthManager.shared.currentUser?.id else {
            print("❌ TaskPinManager: No authenticated user – cannot create task pin")
            throw TaskError.unauthorized
        }

        let newTask = ProjectTask(
            taskPhotoId: nil,  // Pin-based tasks don't need a photo ID
            projectId: projectId,
            title: title,
            description: description,
            priority: priority,
            status: .upcoming,
            assignedTo: assignedTo,
            dueDate: dueDate,
            estimatedHours: estimatedHours,
            annotationX: Double(location.x),
            annotationY: Double(location.y),
            layerId: layerId,  // Include layer_id for task pins to survive app restarts
            createdBy: currentUserId
        )
        
        print("🆕 TaskPinManager.createTaskPin: Created ProjectTask with coordinates (\(newTask.annotationX), \(newTask.annotationY))")
        
        // Save the task
        print("💾 TaskPinManager.createTaskPin: Saving task to database...")
        let createdTask = try await taskService.createTask(newTask)
        print("✅ TaskPinManager.createTaskPin: Task saved successfully")
        print("   - Created task ID: \(createdTask.id)")
        print("   - Saved coordinates: (\(createdTask.annotationX), \(createdTask.annotationY))")
        
        // Create the pin
        let newPin = TaskPin(
            task: createdTask,
            projectCoordinate: location,
            isSelected: false
        )
        
        print("🎯 TaskPinManager.createTaskPin: Created TaskPin with coordinates \(newPin.projectCoordinate)")
        
        // Add to local array immediately for instant UI feedback
        taskPins.append(newPin)
        print("📱 TaskPinManager.createTaskPin: Added pin to local array. Total pins: \(taskPins.count)")
        
        // Invalidate cache to ensure fresh data on next load
        taskPinsCache.removeValue(forKey: projectId)
        print("🗑️ TaskPinManager.createTaskPin: Invalidated cache for project \(projectId)")
        
        // Cache the new pin position
        pinPositionsCache[newPin.taskId] = newPin.projectCoordinate
        
        print("✅ TaskPinManager: Task pin created and added to UI")
    }
    
    /// Refresh task pins from server (force reload)
    func refreshTaskPins(for projectId: UUID, layerId: UUID? = nil) async {
        print("🔄 TaskPinManager: Force refreshing task pins for project: \(projectId), layerId: \(layerId?.uuidString ?? "all")")
        // Clear cache to force fresh load
        taskPinsCache.removeValue(forKey: projectId)
        // Reload from server
        await loadTaskPins(for: projectId, layerId: layerId)
    }
    
    /// Switch to a specific layer and show only pins for that layer
    func switchToLayer(_ layerId: UUID, for projectId: UUID) async {
        print("🔄 TaskPinManager: Switching to layer: \(layerId)")
        // Load pins filtered by the specific layer
        await loadTaskPins(for: projectId, layerId: layerId)
    }
    
    // MARK: - Pin Update
    /// Update a task pin (and its underlying task)
    func updateTaskPin(_ pin: TaskPin) async throws {
        // Update the task in the backend
        let updatedTask = try await taskService.updateTask(pin.task)
        // Update the pin in the local array
        if let index = taskPins.firstIndex(where: { $0.taskId == pin.taskId }) {
            let updatedPin = TaskPin(
                task: updatedTask,
                projectCoordinate: pin.projectCoordinate,
                isSelected: pin.isSelected
            )
            taskPins[index] = updatedPin
        }
    }

    // MARK: - Pin Delete
    /// Delete a task pin (and its underlying task)
    func deleteTaskPin(_ pin: TaskPin) async throws {
        // Delete the task in the backend
        try await taskService.deleteTask(id: pin.taskId)
        // Remove the pin from the local array
        taskPins.removeAll { $0.taskId == pin.taskId }
    }
}
