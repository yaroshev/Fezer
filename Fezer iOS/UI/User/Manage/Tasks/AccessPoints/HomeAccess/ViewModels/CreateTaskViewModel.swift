import Foundation
import SwiftUI
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Home Access: Create Task ViewModel
/// ViewModel for CreateTaskSheet - Contains only task creation business logic
@MainActor
class CreateTaskViewModel: ObservableObject {
    
    // MARK: - Dependencies
    private let taskService = TaskService.shared
    private let teamManager = TeamManager.shared
    private let userManager = UserManagementService.shared
    private let authManager = AuthManager.shared
    
    // MARK: - Form Data
    @Published var title = ""
    @Published var description = ""
    @Published var priority = FezerTaskPriority.medium
    @Published var selectedProjectId: UUID? = nil
    @Published var startDate: Date = Date()
    @Published var dueDate: Date = Date().addingTimeInterval(3600)
    @Published var estimatedDurationDays: Int = 0
    @Published var estimatedDurationHours: Int = 1
    @Published var estimatedDurationMinutes: Int = 0
    @Published var hasDueDate = false
    @Published var selectedAssignee: UUID? = nil
    @Published var selectedTeam: UUID? = nil
    @Published var blueprintFiles: [SelectedFile] = []
    
    // Location
    @Published var selectedLocationId: UUID? = nil
    @Published var availableLocations: [LocationWithProgress] = []
    @Published var locationNodes: [LocationTreeNode] = []
    @Published var isLoadingLocations = false
    
    // Assignee permissions
    @Published var assigneeCanEdit = false
    @Published var assigneeCanComplete = true
    @Published var assigneeCanLeave = false
    
    // MARK: - UI State
    @Published var showTeamPicker = false
    @Published var showUserPicker = false
    @Published var showCreateTeam = false
    @Published var showBlueprintPicker = false
    
    // MARK: - Loading & Error States
    @Published var isSaving = false
    @Published var errorMessage: String? = nil
    @Published var showSuccessMessage = false
    
    // MARK: - Available Data
    @Published var availableUsers: [User] = []
    @Published var availableTeams: [Team] = []
    
    // MARK: - File Types
    var allowedFileTypes: [UTType] {
        [
            .pdf,
            .jpeg,
            .png,
            .gif,
            .tiff,
            .bmp,
            UTType(filenameExtension: "doc") ?? .data,
            UTType(filenameExtension: "docx") ?? .data,
            UTType(filenameExtension: "xls") ?? .data,
            UTType(filenameExtension: "xlsx") ?? .data,
            UTType(filenameExtension: "ppt") ?? .data,
            UTType(filenameExtension: "pptx") ?? .data
        ]
    }
    
    // MARK: - Pin-based creation support
    var blueprint: Blueprint? = nil
    var pinLocation: CGPoint? = nil
    var project: Project? = nil
    
    var totalEstimatedMinutes: Int {
        (estimatedDurationDays * 8 * 60) + (estimatedDurationHours * 60) + estimatedDurationMinutes
    }
    
    func setEstimatedDuration(from totalMinutes: Int) {
        estimatedDurationDays = totalMinutes / (8 * 60)
        let remainder = totalMinutes % (8 * 60)
        estimatedDurationHours = remainder / 60
        estimatedDurationMinutes = remainder % 60
    }
    
    // MARK: - Media selections from PhotosPicker
    @Published var selectedMediaItems: [PhotosPickerItem] = []
    @Published var mediaFiles: [SelectedFile] = []
    
    // MARK: - Data Loading
    func loadUsersAndTeams() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadAvailableUsers() }
            group.addTask { await self.loadAvailableTeams() }
        }
    }
    
    private func loadAvailableUsers() async {
        do {
            let users = try await userManager.fetchAllUsers()
            availableUsers = users
        } catch {
            print("❌ CreateTaskViewModel: Error loading users: \(error)")
            handleError(error, context: "loading users")
        }
    }
    
    private func loadAvailableTeams() async {
        do {
            let teams = try await teamManager.fetchAllTeams()
            availableTeams = teams
        } catch {
            print("❌ CreateTaskViewModel: Error loading teams: \(error)")
            handleError(error, context: "loading teams")
        }
    }
    
    // MARK: - Location Loading
    func loadLocationsForProject(_ projectId: UUID) async {
        guard let project = ProjectManager.shared.projects.first(where: { $0.id == projectId }),
              let companyId = project.companyId else {
            availableLocations = []
            locationNodes = []
            return
        }
        isLoadingLocations = true
        do {
            let locs = try await LocationService.shared.fetchLocationsWithProgress(projectId: projectId)
            availableLocations = locs
            locationNodes = buildLocationTree(from: locs)
        } catch {
            availableLocations = []
            locationNodes = []
        }
        isLoadingLocations = false
    }
    
    private func buildLocationTree(from locations: [LocationWithProgress]) -> [LocationTreeNode] {
        let byParent = Dictionary(grouping: locations) { $0.parentLocationId }
        return buildChildren(parentId: nil, lookup: byParent, depth: 0)
    }
    
    private func buildChildren(parentId: UUID?, lookup: [UUID?: [LocationWithProgress]], depth: Int) -> [LocationTreeNode] {
        guard let children = lookup[parentId] else { return [] }
        return children
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { loc in
                let childNodes = buildChildren(parentId: loc.id, lookup: lookup, depth: depth + 1)
                return LocationTreeNode(location: loc, children: childNodes, depth: depth)
            }
    }
    
    var selectedLocationLabel: String? {
        guard let id = selectedLocationId else { return nil }
        return locationBreadcrumb(for: id)
    }

    struct FlatLocation: Identifiable {
        let location: LocationWithProgress
        let depth: Int
        var id: UUID { location.id }
    }

    var flatLocationsWithDepth: [FlatLocation] {
        var result: [FlatLocation] = []
        func flatten(_ nodes: [LocationTreeNode]) {
            for node in nodes {
                result.append(FlatLocation(location: node.location, depth: node.depth))
                flatten(node.children)
            }
        }
        flatten(locationNodes)
        return result
    }

    private func locationBreadcrumb(for id: UUID) -> String {
        var chain: [String] = []
        var currentId: UUID? = id
        while let cid = currentId, let loc = availableLocations.first(where: { $0.id == cid }) {
            chain.insert(loc.name, at: 0)
            currentId = loc.parentLocationId
        }
        return chain.joined(separator: " › ")
    }
    
    // MARK: - Task Creation
    func createTask() async {
        guard !title.isEmpty else {
            errorMessage = "Task title is required"
            return
        }
        
        guard let currentUser = authManager.currentUser else {
            errorMessage = "User not authenticated"
            return
        }
        
        isSaving = true
        errorMessage = nil
        
        do {
            if let blueprint = blueprint, let pinLocation = pinLocation, let project = project {
                // Pin-based creation: create a task pin
                let estimatedHoursValue = totalEstimatedMinutes > 0 ? Double(totalEstimatedMinutes) / 60.0 : nil
                try await TaskPinManager.shared.createTaskPin(
                    at: pinLocation,
                    layerId: blueprint.id,
                    projectId: project.id,
                    title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                    description: description.isEmpty ? "" : description,
                    priority: TaskPriority(rawValue: priority.rawValue) ?? .medium,
                    assignedTo: selectedAssignee,
                    dueDate: hasDueDate ? dueDate : nil,
                    estimatedHours: estimatedHoursValue
                )
                print("✅ CreateTaskViewModel: Task pin created successfully")
                showSuccessMessage = true
            } else {
                // Regular task creation
                let estimatedHoursValue = totalEstimatedMinutes > 0 ? Double(totalEstimatedMinutes) / 60.0 : nil
                // Start date in future → upcoming; today or past → active
                let status: FezerTaskStatus = startDate > Date() ? .upcoming : .active
                let task = FezerTask(
                    title: title,
                    description: description.isEmpty ? nil : description,
                    categoryId: nil,
                    projectId: selectedProjectId,
                    locationId: selectedLocationId,
                    priority: priority,
                    status: status,
                    assignedTo: selectedAssignee,
                    assignedTeams: selectedTeam != nil ? [selectedTeam!] : [],
                    createdBy: currentUser.id,
                    startDate: startDate,
                    dueDate: hasDueDate ? dueDate : nil,
                    estimatedHours: estimatedHoursValue,
                    location: nil,
                    safetyRequirements: nil,
                    materialsNeeded: nil,
                    dependencies: nil,
                    instructions: nil,
                    assigneeCanEdit: assigneeCanEdit,
                    assigneeCanComplete: assigneeCanComplete,
                    assigneeCanLeave: assigneeCanLeave
                )
                let createdTask = try await taskService.createTask(task)
                
                print("📎 CreateTaskViewModel: Task created. Checking for attachments...")
                print("📎 CreateTaskViewModel: Blueprint files: \(blueprintFiles.count)")
                print("📎 CreateTaskViewModel: Media files: \(mediaFiles.count)")
                
                // Upload attachments if any
                if !blueprintFiles.isEmpty || !mediaFiles.isEmpty {
                    await uploadTaskAttachments(taskId: createdTask.id)
                } else {
                    print("📎 CreateTaskViewModel: No attachments to upload")
                }
                
                print("✅ CreateTaskViewModel: Task created successfully")
                showSuccessMessage = true
            }
        } catch {
            print("❌ CreateTaskViewModel: Error creating task: \(error)")
            handleError(error, context: "creating task")
        }
        
        isSaving = false
    }
    
    // MARK: - File Handling
    func handleFileImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            addBlueprintFiles(urls)
        case .failure(let error):
            errorMessage = "Failed to select files: \(error.localizedDescription)"
        }
    }
    
    private func addBlueprintFiles(_ urls: [URL]) {
        for url in urls {
            do {
                let data = try Data(contentsOf: url)
                let file = SelectedFile(
                    url: url,
                    name: url.lastPathComponent,
                    data: data,
                    type: .document(data)
                )
                blueprintFiles.append(file)
            } catch {
                print("❌ CreateTaskViewModel: Error reading file \(url.lastPathComponent): \(error)")
                errorMessage = "Failed to read file: \(url.lastPathComponent)"
            }
        }
    }
    
    func removeBlueprint(_ file: SelectedFile) {
        blueprintFiles.removeAll { $0.id == file.id }
    }
    
    func removeMediaFile(_ file: SelectedFile) {
        mediaFiles.removeAll { $0.id == file.id }
        print("📎 CreateTaskViewModel: Removed media file: \(file.name). Remaining: \(mediaFiles.count)")
    }
    
    // MARK: - File Upload
    private func uploadTaskAttachments(taskId: UUID) async {
        let totalFiles = blueprintFiles.count + mediaFiles.count
        print("📎 CreateTaskViewModel: Uploading \(totalFiles) attachments (docs: \(blueprintFiles.count), media: \(mediaFiles.count)) for task \(taskId)")
        
        do {
            // Upload blueprint files (documents)
            for file in blueprintFiles {
                let fileType = getFileType(from: file)
                try await taskService.uploadTaskAttachment(
                    taskId: taskId,
                    fileData: file.data,
                    fileName: file.name,
                    fileType: fileType,
                    description: nil
                )
                print("✅ CreateTaskViewModel: Uploaded blueprint file: \(file.name)")
            }
            
            // Upload media files (images/videos)
            for file in mediaFiles {
                let fileType = getFileType(from: file)
                try await taskService.uploadTaskAttachment(
                    taskId: taskId,
                    fileData: file.data,
                    fileName: file.name,
                    fileType: fileType,
                    description: nil
                )
                print("✅ CreateTaskViewModel: Uploaded media file: \(file.name)")
            }
            
            print("✅ CreateTaskViewModel: All \(totalFiles) attachments uploaded successfully")
            
        } catch {
            print("❌ CreateTaskViewModel: Error uploading attachments: \(error)")
            handleError(error, context: "uploading attachments")
        }
    }
    
    // Helper method to determine file type
    private func getFileType(from file: SelectedFile) -> String {
        switch file.type {
        case .document(_):
            // Try to determine MIME type from file extension
            let fileExtension = file.url.pathExtension.lowercased()
            switch fileExtension {
            case "pdf":
                return "application/pdf"
            case "doc":
                return "application/msword"
            case "docx":
                return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
            case "xls":
                return "application/vnd.ms-excel"
            case "xlsx":
                return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            case "ppt":
                return "application/vnd.ms-powerpoint"
            case "pptx":
                return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
            case "jpg", "jpeg":
                return "image/jpeg"
            case "png":
                return "image/png"
            case "gif":
                return "image/gif"
            case "tiff", "tif":
                return "image/tiff"
            case "bmp":
                return "image/bmp"
            default:
                return "application/octet-stream"
            }
        case .media(_):
            // For media files, try to determine from file name or default to jpeg
            let fileExtension = file.url.pathExtension.lowercased()
            switch fileExtension {
            case "jpg", "jpeg":
                return "image/jpeg"
            case "png":
                return "image/png"
            case "gif":
                return "image/gif"
            case "mp4":
                return "video/mp4"
            case "mov":
                return "video/quicktime"
            default:
                return "image/jpeg" // Default for media files
            }
        }
    }
    
    // MARK: - Media Handling
    func processSelectedMediaItems() async {
        for item in selectedMediaItems {
            do {
                if let data = try await item.loadTransferable(type: Data.self) {
                    // Determine file extension from supported content types
                    let fileExtension = getFileExtensionFromPhotoItem(item)
                    let filename = "\(UUID().uuidString).\(fileExtension)"
                    
                    let file = SelectedFile(
                        url: URL(fileURLWithPath: filename),
                        name: filename,
                        data: data,
                        type: .media(data)
                    )
                    // Avoid duplicates
                    if !mediaFiles.contains(where: { $0.id == file.id }) {
                        mediaFiles.append(file)
                        print("✅ CreateTaskViewModel: Added media file: \(filename) (\(data.count) bytes)")
                    }
                }
            } catch {
                print("❌ CreateTaskViewModel: Failed to load media item: \(error)")
                handleError(error, context: "loading media")
            }
        }
    }
    
    // Helper method to get file extension from PhotosPickerItem
    private func getFileExtensionFromPhotoItem(_ item: PhotosPickerItem) -> String {
        // Check supported content types to determine file extension
        if let contentType = item.supportedContentTypes.first {
            switch contentType.identifier {
            case "public.jpeg":
                return "jpg"
            case "public.png":
                return "png"
            case "com.compuserve.gif":
                return "gif"
            case "public.tiff":
                return "tiff"
            case "com.microsoft.bmp":
                return "bmp"
            case "public.heic":
                return "heic"
            case "public.heif":
                return "heif"
            case "public.mpeg-4":
                return "mp4"
            case "com.apple.quicktime-movie":
                return "mov"
            default:
                // Check if it's an image or video type
                if contentType.conforms(to: .image) {
                    return "jpg" // Default for images
                } else if contentType.conforms(to: .movie) {
                    return "mp4" // Default for videos
                } else {
                    return "jpg" // Fallback
                }
            }
        }
        return "jpg" // Default fallback
    }
    
    // MARK: - Error Handling
    private func handleError(_ error: Error, context: String) {
        let message = "Error \(context): \(error.localizedDescription)"
        errorMessage = message
    }
}

// MARK: - Supporting Types
struct SelectedFile: Identifiable {
    enum FileType {
        case document(Data)
        case media(Data) // can represent image or video raw data
    }
    
    let id: UUID = UUID()
    let url: URL
    let name: String
    let data: Data
    let type: FileType
} 