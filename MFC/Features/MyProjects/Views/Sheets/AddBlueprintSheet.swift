import SwiftUI
import UniformTypeIdentifiers
import UIKit

// MARK: - Add Blueprint Sheet
struct AddBlueprintSheet: View {
    let project: Project
    let blueprintService: BlueprintService  // Accept blueprint service as parameter
    let currentPhase: ProjectPhase?
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManager = UserManagementService.shared
    @StateObject private var teamManager = TeamManager.shared
    
    @State private var pendingBlueprints: [PendingBlueprint] = [PendingBlueprint()]
    @State private var availableManagers: [User] = []
    @State private var isLoading = false
    @State private var isUploading = false
    @State private var errorMessage: String?
    @State private var showingFilePicker = false
    @State private var showingImagePicker = false
    @State private var showingCamera = false
    @State private var showingSourceActionSheet = false
    @State private var currentEditingIndex: Int = 0
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    
    private let floorOptions = [
        "Basement", "Ground Floor", "1st Floor", "2nd Floor", 
        "3rd Floor", "4th Floor", "5th Floor", "Roof"
    ]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                headerSection
                
                // Blueprints List
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(pendingBlueprints.indices, id: \.self) { index in
                            BlueprintFormCard(
                                blueprint: $pendingBlueprints[index],
                                index: index,
                                availableManagers: availableManagers,
                                canDelete: pendingBlueprints.count > 1,
                                onDelete: { deleteBlueprintAt(index) },
                                onSelectFile: { showSourceOptionsFor(index) }
                            )
                        }
                        
                        // Add Another Button
                        addAnotherButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
                
                // Bottom Action Bar
                bottomActionBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Blueprints")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isUploading)
                }
            }
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.pdf, .png, .jpeg, .image, UTType("image/x-adobe-dng")].compactMap { $0 },
            allowsMultipleSelection: true
        ) { result in
            handleFileSelection(result)
        }
        .sheet(isPresented: $showingImagePicker) {
            ImagePicker(sourceType: imagePickerSourceType) { images in
                handleImageSelection(images)
            }
        }
        .actionSheet(isPresented: $showingSourceActionSheet) {
            ActionSheet(
                title: Text("Select Source"),
                message: Text("Choose where to get your blueprint"),
                buttons: [
                    .default(Text("Photo Library")) {
                        imagePickerSourceType = .photoLibrary
                        showingImagePicker = true
                    },
                    .default(Text("Camera")) {
                        imagePickerSourceType = .camera
                        showingImagePicker = true
                    },
                    .default(Text("Files")) {
                        showingFilePicker = true
                    },
                    .cancel()
                ]
            )
        }
        .task {
            await loadManagers()
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add Blueprints")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    if let phase = currentPhase {
                        Text("Upload blueprints to \(phase.name) in \(project.name)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        Text("Upload multiple blueprints for \(project.name)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                if !pendingBlueprints.isEmpty {
                    Button(allSelected ? "Deselect All" : "Select Files") {
                        if allSelected {
                            clearAllFiles()
                        } else {
                            currentEditingIndex = -1 // Indicate bulk selection
                            showSourceOptionsFor(-1)
                        }
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
            }
            
            // Upload Summary
            if !validBlueprints.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    
                    Text("\(validBlueprints.count) blueprint\(validBlueprints.count == 1 ? "" : "s") ready")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("Total: \(formatTotalSize())")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var addAnotherButton: some View {
        Button {
            addAnotherBlueprint()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Text("Add Another Blueprint")
                    .font(.headline)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await uploadAllBlueprints()
                }
            } label: {
                HStack {
                    if isUploading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "icloud.and.arrow.up.fill")
                            .font(.title3)
                    }
                    
                    Text(isUploading ? "Uploading..." : "Upload \(validBlueprints.count) Blueprint\(validBlueprints.count == 1 ? "" : "s")")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(canUpload ? Color.blue : Color.gray)
                .cornerRadius(16)
            }
            .disabled(!canUpload || isUploading)
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Computed Properties
    
    private var validBlueprints: [PendingBlueprint] {
        pendingBlueprints.filter { $0.isValid }
    }
    
    private var canUpload: Bool {
        !validBlueprints.isEmpty && !isUploading
    }
    
    private var allSelected: Bool {
        pendingBlueprints.allSatisfy { $0.fileData != nil }
    }
    
    // MARK: - Methods
    
    private func loadManagers() async {
        isLoading = true
        
        do {
            let allUsers = try await userManager.fetchAllUsers()
            availableManagers = allUsers.filter { user in
                user.role == .admin || user.role == .employee
            }
        } catch {
            print("Failed to load managers: \(error)")
            availableManagers = []
        }
        
        isLoading = false
    }
    
    private func addAnotherBlueprint() {
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingBlueprints.append(PendingBlueprint())
        }
    }
    
    private func deleteBlueprintAt(_ index: Int) {
        guard pendingBlueprints.count > 1 else { return }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingBlueprints.remove(at: index)
        }
    }
    
    private func showSourceOptionsFor(_ index: Int) {
        currentEditingIndex = index
        showingSourceActionSheet = true
    }
    
    private func handleImageSelection(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        
        if currentEditingIndex == -1 {
            // Bulk selection - distribute images across empty slots
            handleBulkImageSelection(images)
        } else {
            // Single image selection
            handleSingleImageSelection(images.first, for: currentEditingIndex)
        }
    }
    
    private func handleBulkImageSelection(_ images: [UIImage]) {
        var imageIndex = 0
        
        // First fill empty slots
        for index in pendingBlueprints.indices {
            guard imageIndex < images.count else { break }
            
            if pendingBlueprints[index].fileData == nil {
                handleSingleImageSelection(images[imageIndex], for: index)
                imageIndex += 1
            }
        }
        
        // Add new slots for remaining images
        while imageIndex < images.count {
            pendingBlueprints.append(PendingBlueprint())
            let newIndex = pendingBlueprints.count - 1
            handleSingleImageSelection(images[imageIndex], for: newIndex)
            imageIndex += 1
        }
    }
    
    private func handleSingleImageSelection(_ image: UIImage?, for index: Int) {
        guard let image = image, index < pendingBlueprints.count else { return }
        
        Task {
            let identifier = "blueprint_\(Date().timeIntervalSince1970)_\(index)"
            
            // Use optimization service for large images (especially DNG from drone)
            if let optimizedImage = await ImageOptimizationService.shared.optimizeImage(image, identifier: identifier) {
                // Convert optimized image to JPEG data
                guard let imageData = optimizedImage.jpegData(compressionQuality: 0.8) else {
                    await MainActor.run {
                        errorMessage = "Failed to process optimized image"
                    }
                    return
                }
                
                let fileName = "Blueprint_\(Date().timeIntervalSince1970).jpg"
                
                await MainActor.run {
                    pendingBlueprints[index].fileData = imageData
                    pendingBlueprints[index].fileName = fileName
                    pendingBlueprints[index].fileType = "image/jpeg"
                    
                    // Auto-fill name if empty
                    if pendingBlueprints[index].name.isEmpty {
                        pendingBlueprints[index].name = "Blueprint \(index + 1)"
                    }
                }
            } else {
                // Fallback to original image processing
                guard let imageData = image.jpegData(compressionQuality: 0.8) else {
                    await MainActor.run {
                        errorMessage = "Failed to process image"
                    }
                    return
                }
                
                let fileName = "Blueprint_\(Date().timeIntervalSince1970).jpg"
                
                await MainActor.run {
                    pendingBlueprints[index].fileData = imageData
                    pendingBlueprints[index].fileName = fileName
                    pendingBlueprints[index].fileType = "image/jpeg"
                    
                    // Auto-fill name if empty
                    if pendingBlueprints[index].name.isEmpty {
                        pendingBlueprints[index].name = "Blueprint \(index + 1)"
                    }
                }
            }
        }
    }
    
    private func clearAllFiles() {
        for index in pendingBlueprints.indices {
            pendingBlueprints[index].clearFile()
        }
    }
    
    private func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if currentEditingIndex == -1 {
                // Bulk selection - distribute files across empty slots
                handleBulkFileSelection(urls)
            } else {
                // Single file selection
                handleSingleFileSelection(urls.first, for: currentEditingIndex)
            }
            
        case .failure(let error):
            errorMessage = "File selection failed: \(error.localizedDescription)"
        }
    }
    
    private func handleBulkFileSelection(_ urls: [URL]) {
        var urlIndex = 0
        
        // First fill empty slots
        for index in pendingBlueprints.indices {
            guard urlIndex < urls.count else { break }
            
            if pendingBlueprints[index].fileData == nil {
                handleSingleFileSelection(urls[urlIndex], for: index)
                urlIndex += 1
            }
        }
        
        // Add new slots for remaining files
        while urlIndex < urls.count {
            pendingBlueprints.append(PendingBlueprint())
            let newIndex = pendingBlueprints.count - 1
            handleSingleFileSelection(urls[urlIndex], for: newIndex)
            urlIndex += 1
        }
    }
    
    private func handleSingleFileSelection(_ url: URL?, for index: Int) {
        guard let url = url, index < pendingBlueprints.count else { return }
        
        // Start accessing security scoped resource
        let startedAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if startedAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        do {
            let fileData = try Data(contentsOf: url)
            let fileName = url.lastPathComponent
            let fileType = url.pathExtension.lowercased()
            
            pendingBlueprints[index].fileData = fileData
            pendingBlueprints[index].fileName = fileName
            // Determine proper MIME type
            switch fileType {
            case "pdf":
                pendingBlueprints[index].fileType = "application/pdf"
            case "jpg", "jpeg":
                pendingBlueprints[index].fileType = "image/jpeg"
            case "png":
                pendingBlueprints[index].fileType = "image/png"
            case "webp":
                pendingBlueprints[index].fileType = "image/webp"
            default:
                pendingBlueprints[index].fileType = "application/octet-stream"
            }
            
            // Auto-fill name if empty
            if pendingBlueprints[index].name.isEmpty {
                pendingBlueprints[index].name = url.deletingPathExtension().lastPathComponent
            }
            
        } catch {
            errorMessage = "Failed to load file: \(error.localizedDescription)"
            print("File access error: \(error)")
        }
    }
    
    private func uploadAllBlueprints() async {
        isUploading = true
        errorMessage = nil
        
        let blueprintsToUpload = validBlueprints
        
        guard !blueprintsToUpload.isEmpty else {
            errorMessage = "Please add at least one valid blueprint"
            isUploading = false
            return
        }
        
        do {
            // Upload all blueprints concurrently
            try await withThrowingTaskGroup(of: Void.self) { group in
                for blueprint in blueprintsToUpload {
                    group.addTask {
                        let finalDescription = blueprint.buildDescription()
                        
                        _ = try await blueprintService.addBlueprint(
                            to: project.id,
                            name: blueprint.name,
                            description: finalDescription,
                            fileData: blueprint.fileData!,
                            fileName: blueprint.fileName,
                            fileType: blueprint.fileType,
                            phaseId: currentPhase?.id
                        )
                    }
                }
                
                // Wait for all uploads to complete
                try await group.waitForAll()
            }
            
            await MainActor.run {
                dismiss()
            }
            
        } catch {
            await MainActor.run {
                isUploading = false
                errorMessage = "Upload failed: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatTotalSize() -> String {
        let totalBytes = validBlueprints.compactMap { $0.fileData?.count }.reduce(0, +)
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(totalBytes))
    }
}

// MARK: - Pending Blueprint Model
struct PendingBlueprint {
    var name: String = ""
    var description: String = ""
    var floorLevel: String = "Ground Floor"
    var assignedManager: User?
    var fileData: Data?
    var fileName: String = ""
    var fileType: String = ""
    
    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && fileData != nil
    }
    
    mutating func clearFile() {
        fileData = nil
        fileName = ""
        fileType = ""
    }
    
    func buildDescription() -> String? {
        var components: [String] = []
        
        if !description.isEmpty {
            components.append(description)
        }
        
        components.append("Floor: \(floorLevel)")
        
        if let manager = assignedManager {
            let managerName = "\(manager.firstName ?? "") \(manager.lastName ?? "")".trimmingCharacters(in: .whitespaces)
            if !managerName.isEmpty {
                components.append("Manager: \(managerName)")
            }
        }
        
        return components.isEmpty ? nil : components.joined(separator: "\n")
    }
    
    func formatFileSize() -> String {
        guard let data = fileData else { return "" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(data.count))
    }
}

// MARK: - Blueprint Form Card
struct BlueprintFormCard: View {
    @Binding var blueprint: PendingBlueprint
    let index: Int
    let availableManagers: [User]
    let canDelete: Bool
    let onDelete: () -> Void
    let onSelectFile: () -> Void
    
    @State private var isExpanded = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("Blueprint \(index + 1)")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    if !blueprint.name.isEmpty {
                        Text("• \(blueprint.name)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    // Status indicator
                    Image(systemName: blueprint.isValid ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline)
                        .foregroundColor(blueprint.isValid ? .green : .secondary)
                    
                    if canDelete {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.subheadline)
                                .foregroundColor(.red)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
            
            // Form Fields
            if isExpanded {
                VStack(spacing: 16) {
                // Blueprint Name
                VStack(alignment: .leading, spacing: 8) {
                    Text("Blueprint Name")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    TextField("e.g., Main Floor Plan, Electrical Layout", text: $blueprint.name)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                // File Selection
                VStack(alignment: .leading, spacing: 8) {
                    Text("Blueprint File")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Button(action: onSelectFile) {
                        HStack(spacing: 12) {
                            Image(systemName: blueprint.fileData != nil ? "checkmark.circle.fill" : "doc.badge.plus")
                                .font(.title2)
                                .foregroundColor(blueprint.fileData != nil ? .green : .blue)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(blueprint.fileData != nil ? blueprint.fileName : "Select File")
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                
                                Text(blueprint.fileData != nil ? blueprint.formatFileSize() : "Camera, Photos, or Files")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(blueprint.fileData != nil ? Color.green : Color.blue, lineWidth: 1)
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Floor Level and Manager Row
                HStack(spacing: 12) {
                    // Floor Level
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Floor")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        TextField("e.g., Ground Floor, Level 2", text: $blueprint.floorLevel)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                    
                    // Project Manager
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Manager")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Menu {
                            Button("No Manager") {
                                blueprint.assignedManager = nil
                            }
                            
                            Divider()
                            
                            ForEach(availableManagers, id: \.id) { manager in
                                Button("\(manager.firstName ?? "") \(manager.lastName ?? "")".trimmingCharacters(in: .whitespaces)) {
                                    blueprint.assignedManager = manager
                                }
                            }
                        } label: {
                            HStack {
                                Text(blueprint.assignedManager?.displayName ?? "Select Manager")
                                    .foregroundColor(blueprint.assignedManager != nil ? .primary : .secondary)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(8)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(6)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                
                // Optional Description
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notes (Optional)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    TextField("Add notes about this blueprint...", text: $blueprint.description, axis: .vertical)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .lineLimit(2...4)
                }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

// MARK: - Image Picker
struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onImageSelected: ([UIImage]) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        picker.mediaTypes = ["public.image"]
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImageSelected([image])
            }
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

