import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import UIKit
import PhotosUI
import PDFKit

// MARK: - Add Blueprint Sheet
struct AddBlueprintSheet: View {
    let project: Project
    let blueprintService: BlueprintService  // Accept blueprint service as parameter
    let currentPhase: ProjectPhase?
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManager = UserManagementService.shared
    @StateObject private var teamManager = TeamManager.shared
    
    @State private var pendingBlueprints: [PendingBlueprint] = []
    @State private var availableManagers: [User] = []
    @State private var isLoading = false
    @State private var isUploading = false
    @State private var errorMessage: String?
    @State private var showingFilePicker = false
    @State private var showingImagePicker = false
    @State private var showingCamera = false
    @State private var showingSourceActionSheet = false
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var showingPreview: PendingBlueprint?
    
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
                                canDelete: true,
                                onDelete: { deleteBlueprintAt(index) },
                                onPreview: { showingPreview = pendingBlueprints[index] }
                            )
                        }
                        
                        // Add Documents Button
                        addDocumentsButton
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
            MultiImagePicker(sourceType: imagePickerSourceType) { images in
                handleImageSelection(images)
            }
        }
        .photosPicker(
            isPresented: $showingImagePicker,
            selection: $selectedPhotos,
            maxSelectionCount: 10,
            matching: .images
        )
        .onChange(of: selectedPhotos) { newItems in
            Task {
                await handlePhotosPickerSelection(newItems)
            }
        }
        .actionSheet(isPresented: $showingSourceActionSheet) {
            ActionSheet(
                title: Text("Select Source"),
                message: Text("Choose where to get your blueprints"),
                buttons: [
                    .default(Text("Photo Library")) {
                        showingImagePicker = true
                    },
                    .default(Text("Camera")) {
                        imagePickerSourceType = .camera
                        showingImagePicker = true
                    },
                    .default(Text("Documents")) {
                        showingFilePicker = true
                    },
                    .cancel()
                ]
            )
        }
        .sheet(item: $showingPreview) { blueprint in
            FilePreviewSheet(blueprint: blueprint)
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
    
    private var addDocumentsButton: some View {
        Button {
            showingSourceActionSheet = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Text("Add Documents")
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
    
    // MARK: - Methods
    
    private func loadManagers() async {
        isLoading = true
        
        do {
            let allUsers = try await userManager.fetchAllUsers()
            availableManagers = allUsers.filter { user in
                user.role == .admin || user.role == .developer || user.role == .employee
            }
        } catch {
            print("Failed to load managers: \(error)")
            availableManagers = []
        }
        
        isLoading = false
    }
    
    private func deleteBlueprintAt(_ index: Int) {
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingBlueprints.remove(at: index)
        }
    }
    
    private func handleImageSelection(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        
        for image in images {
            addBlueprintFromImage(image)
        }
    }
    
    private func handlePhotosPickerSelection(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                await MainActor.run {
                    addBlueprintFromImage(image)
                }
            }
        }
    }
    
    private func addBlueprintFromImage(_ image: UIImage) {
        Task {
            let identifier = "blueprint_\(Date().timeIntervalSince1970)_\(pendingBlueprints.count)"
            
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
                    let newBlueprint = PendingBlueprint(
                        name: fileName.replacingOccurrences(of: ".jpg", with: ""),
                        fileData: imageData,
                        fileName: fileName,
                        fileType: "image/jpeg"
                    )
                    pendingBlueprints.append(newBlueprint)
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
                    let newBlueprint = PendingBlueprint(
                        name: fileName.replacingOccurrences(of: ".jpg", with: ""),
                        fileData: imageData,
                        fileName: fileName,
                        fileType: "image/jpeg"
                    )
                    pendingBlueprints.append(newBlueprint)
                }
            }
        }
    }
    
    private func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            for url in urls {
                addBlueprintFromFile(url)
            }
            
        case .failure(let error):
            errorMessage = "File selection failed: \(error.localizedDescription)"
        }
    }
    
    private func addBlueprintFromFile(_ url: URL) {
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
            
            // Determine proper MIME type
            let mimeType: String
            switch fileType {
            case "pdf":
                mimeType = "application/pdf"
            case "jpg", "jpeg":
                mimeType = "image/jpeg"
            case "png":
                mimeType = "image/png"
            case "webp":
                mimeType = "image/webp"
            default:
                mimeType = "application/octet-stream"
            }
            
            let blueprintName = url.deletingPathExtension().lastPathComponent
            
            let newBlueprint = PendingBlueprint(
                name: blueprintName,
                fileData: fileData,
                fileName: fileName,
                fileType: mimeType
            )
            pendingBlueprints.append(newBlueprint)
            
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
struct PendingBlueprint: Identifiable {
    let id = UUID()
    var name: String = ""
    var description: String = ""
    var floorLevel: String = "Ground Floor"
    var assignedManager: User?
    var fileData: Data?
    var fileName: String = ""
    var fileType: String = ""
    
    init(name: String = "", description: String = "", floorLevel: String = "Ground Floor", assignedManager: User? = nil, fileData: Data? = nil, fileName: String = "", fileType: String = "") {
        self.name = name
        self.description = description
        self.floorLevel = floorLevel
        self.assignedManager = assignedManager
        self.fileData = fileData
        self.fileName = fileName
        self.fileType = fileType
    }
    
    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && fileData != nil
    }
    
    var isPDF: Bool {
        fileType == "application/pdf"
    }
    
    var isImage: Bool {
        fileType.hasPrefix("image/")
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
    
    func generateThumbnail() -> UIImage? {
        guard let data = fileData else { return nil }
        
        if isPDF {
            return generatePDFThumbnail(from: data)
        } else if isImage {
            return UIImage(data: data)
        }
        
        return nil
    }
    
    private func generatePDFThumbnail(from data: Data) -> UIImage? {
        guard let pdfDocument = PDFDocument(data: data),
              let pdfPage = pdfDocument.page(at: 0) else { return nil }
        
        let pageRect = pdfPage.bounds(for: .mediaBox)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200 * pageRect.height / pageRect.width))
        
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: renderer.format.bounds.size))
            
            context.cgContext.translateBy(x: 0, y: renderer.format.bounds.size.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            
            pdfPage.draw(with: .mediaBox, to: context.cgContext)
        }
    }
}

// MARK: - Blueprint Form Card
struct BlueprintFormCard: View {
    @Binding var blueprint: PendingBlueprint
    let index: Int
    let availableManagers: [User]
    let canDelete: Bool
    let onDelete: () -> Void
    let onPreview: () -> Void
    
    @State private var isExpanded = true
    @State private var thumbnail: UIImage?
    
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
                    
                    Text(blueprint.name.isEmpty ? "Blueprint \(index + 1)" : blueprint.name)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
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
                
                // File Info with Thumbnail
                VStack(alignment: .leading, spacing: 8) {
                    Text("File")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    HStack(spacing: 12) {
                        // Thumbnail
                        if let thumbnail = thumbnail {
                            Button(action: onPreview) {
                                Image(uiImage: thumbnail)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 60)
                                    .clipped()
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(PlainButtonStyle())
                        } else {
                            Button(action: onPreview) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(width: 60, height: 60)
                                    .overlay(
                                        Image(systemName: blueprint.isPDF ? "doc.text" : "photo")
                                            .font(.title2)
                                            .foregroundColor(.gray)
                                    )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(blueprint.fileName)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            
                            Text(blueprint.formatFileSize())
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Button(action: onPreview) {
                            Image(systemName: "eye")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.green, lineWidth: 1)
                    )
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
        .onAppear {
            generateThumbnail()
        }
        .onChange(of: blueprint.fileData) { _ in
            generateThumbnail()
        }
    }
    
    private func generateThumbnail() {
        Task {
            if let thumbnail = blueprint.generateThumbnail() {
                await MainActor.run {
                    self.thumbnail = thumbnail
                }
            }
        }
    }
}

// MARK: - File Preview Sheet
struct FilePreviewSheet: View {
    let blueprint: PendingBlueprint
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                if blueprint.isPDF {
                    PDFPreviewView(data: blueprint.fileData ?? Data())
                } else if blueprint.isImage {
                    ImagePreviewView(data: blueprint.fileData ?? Data())
                } else {
                    VStack {
                        Image(systemName: "doc")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        Text("Preview not available")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle(blueprint.fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - PDF Preview View
struct PDFPreviewView: View {
    let data: Data
    
    var body: some View {
        StandardizedPDFPreview(data: data)
    }
}

// MARK: - Image Preview View
struct ImagePreviewView: View {
    let data: Data
    @State private var image: UIImage?
    
    var body: some View {
        Group {
            if let image = image {
                ScrollView([.horizontal, .vertical]) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                ProgressView()
            }
        }
        .onAppear {
            image = UIImage(data: data)
        }
    }
}

// MARK: - Multi Image Picker
struct MultiImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onImagesSelected: ([UIImage]) -> Void
    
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
        let parent: MultiImagePicker
        
        init(_ parent: MultiImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagesSelected([image])
            }
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

