import SwiftUI
import UniformTypeIdentifiers

struct DrawingUploadView: View {
    let projectId: UUID
    let projectName: String
    @StateObject private var drawingManager = ProjectDrawingManager()
    @State private var showingFilePicker = false
    @State private var showingCamera = false
    @State private var showingDocumentPicker = false
    @State private var selectedImage: UIImage?
    @State private var drawingName = ""
    @State private var drawingDescription = ""
    @State private var showingUploadSheet = false
    @State private var selectedFileData: Data?
    @State private var selectedFileName: String = ""
    @State private var selectedFileType: String = ""
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 48))
                        .foregroundColor(.blue)
                    
                    Text("Upload Drawing")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("Add technical drawings, blueprints, or documentation to \(projectName)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding(.top)
                
                // Upload Options
                VStack(spacing: 16) {
                    // Document Picker Button
                    Button(action: {
                        showingDocumentPicker = true
                    }) {
                        HStack(spacing: 16) {
                            Image(systemName: "doc.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                                .frame(width: 32)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Choose from Files")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("Select PDF, JPEG, PNG, or WebP files")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                    
                    // Camera Button
                    Button(action: {
                        showingCamera = true
                    }) {
                        HStack(spacing: 16) {
                            Image(systemName: "camera.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                                .frame(width: 32)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Take Photo")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("Capture a photo of the drawing")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(12)
                    }
                    
                    // Photo Library Button
                    Button(action: {
                        showingFilePicker = true
                    }) {
                        HStack(spacing: 16) {
                            Image(systemName: "photo.fill")
                                .font(.title2)
                                .foregroundColor(.orange)
                                .frame(width: 32)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Choose from Photos")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("Select from your photo library")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal)
                
                // Supported Formats
                VStack(alignment: .leading, spacing: 8) {
                    Text("Supported Formats")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(SupportedDrawingFileType.allCases, id: \.self) { fileType in
                            HStack(spacing: 8) {
                                Image(systemName: fileType == .pdf ? "doc.fill" : "photo.fill")
                                    .foregroundColor(.secondary)
                                    .frame(width: 16)
                                
                                Text(fileType.displayName)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                Text("(\(fileType.fileExtensions.joined(separator: ", ")))")
                                    .font(.caption)
                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top)
                
                Spacer()
                
                // Upload Progress
                if drawingManager.isUploading {
                    VStack(spacing: 12) {
                        ProgressView(value: drawingManager.uploadProgress)
                            .progressViewStyle(LinearProgressViewStyle())
                        
                        Text("Uploading... \(Int(drawingManager.uploadProgress * 100))%")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
            }
            .navigationTitle("Add Drawing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingFilePicker) {
                DrawingImagePicker(image: $selectedImage, sourceType: .photoLibrary)
            }
            .sheet(isPresented: $showingCamera) {
                DrawingImagePicker(image: $selectedImage, sourceType: .camera)
            }
            .sheet(isPresented: $showingDocumentPicker) {
                DocumentPicker { url in
                    handleDocumentSelection(url: url)
                }
            }
            .sheet(isPresented: $showingUploadSheet) {
                DrawingDetailsSheet(
                    drawingName: $drawingName,
                    drawingDescription: $drawingDescription,
                    fileName: selectedFileName,
                    fileSize: selectedFileData?.count ?? 0,
                    onUpload: {
                        uploadDrawing()
                    },
                    onCancel: {
                        resetSelection()
                    }
                )
            }
            .alert("Error", isPresented: $drawingManager.showError) {
                Button("OK") {
                    drawingManager.clearError()
                }
            } message: {
                Text(drawingManager.errorMessage ?? "An error occurred")
            }
            .onChange(of: selectedImage) { image in
                if let image = image {
                    handleImageSelection(image: image)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func handleImageSelection(image: UIImage) {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            drawingManager.errorMessage = "Failed to process image"
            drawingManager.showError = true
            return
        }
        
        selectedFileData = imageData
        selectedFileName = "drawing_\(Date().timeIntervalSince1970).jpg"
        selectedFileType = "image/jpeg"
        drawingName = ""
        drawingDescription = ""
        showingUploadSheet = true
    }
    
    private func handleDocumentSelection(url: URL) {
        do {
            let data = try Data(contentsOf: url)
            selectedFileData = data
            selectedFileName = url.lastPathComponent
            selectedFileType = ProjectDrawingService.shared.detectFileType(from: data, fileName: url.lastPathComponent) ?? ""
            drawingName = (url.lastPathComponent as NSString).deletingPathExtension
            drawingDescription = ""
            showingUploadSheet = true
        } catch {
            drawingManager.errorMessage = "Failed to read file: \(error.localizedDescription)"
            drawingManager.showError = true
        }
    }
    
    private func uploadDrawing() {
        guard let fileData = selectedFileData else { return }
        
        Task {
            let success = await drawingManager.uploadDrawing(
                projectId: projectId,
                name: drawingName.isEmpty ? selectedFileName : drawingName,
                description: drawingDescription.isEmpty ? nil : drawingDescription,
                fileData: fileData,
                fileName: selectedFileName,
                fileType: selectedFileType
            )
            
            if success {
                dismiss()
            }
        }
    }
    
    private func resetSelection() {
        selectedImage = nil
        selectedFileData = nil
        selectedFileName = ""
        selectedFileType = ""
        drawingName = ""
        drawingDescription = ""
        showingUploadSheet = false
    }
}

// MARK: - Drawing Details Sheet

struct DrawingDetailsSheet: View {
    @Binding var drawingName: String
    @Binding var drawingDescription: String
    let fileName: String
    let fileSize: Int
    let onUpload: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("File Information")) {
                    HStack {
                        Text("File Name")
                        Spacer()
                        Text(fileName)
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("File Size")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: Int64(fileSize), countStyle: .file))
                            .foregroundColor(.secondary)
                    }
                }
                
                Section(header: Text("Drawing Details")) {
                    TextField("Drawing Name", text: $drawingName)
                    
                    TextField("Description (Optional)", text: $drawingDescription, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Drawing Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Upload", action: onUpload)
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Image Picker

struct DrawingImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    let sourceType: UIImagePickerController.SourceType
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: DrawingImagePicker
        
        init(_ parent: DrawingImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let uiImage = info[.originalImage] as? UIImage {
                parent.image = uiImage
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

// MARK: - Document Picker

struct DocumentPicker: UIViewControllerRepresentable {
    let onDocumentPicked: (URL) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [
            UTType.pdf,
            UTType.jpeg,
            UTType.png
        ])
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPicker
        
        init(_ parent: DocumentPicker) {
            self.parent = parent
        }
        
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first {
                parent.onDocumentPicked(url)
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
} 