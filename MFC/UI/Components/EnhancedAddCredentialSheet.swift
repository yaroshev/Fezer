import SwiftUI
import UniformTypeIdentifiers

struct SelectedFile: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let data: Data
    let type: FileType
    
    enum FileType {
        case document(Data)
        case image(UIImage)
    }
}

struct EnhancedAddCredentialSheet: View {
    let userId: UUID
    let onComplete: (Credential) -> Void
    
    @StateObject private var credentialsService = CredentialsService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var issuingOrganization = ""
    @State private var issueDate: Date?
    @State private var expiryDate: Date?
    @State private var selectedFiles: [SelectedFile] = []
    @State private var selectedImage: UIImage?
    @State private var showingDocumentPicker = false
    @State private var showingImagePicker = false
    @State private var showingImageSource = false
    @State private var imageSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // FILE SELECTION - PROMINENT SECTION
                    VStack(spacing: 20) {
                        HStack {
                            Text("Files & Images")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Text("\(selectedFiles.count) selected")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        // Large selection buttons
                        HStack(spacing: 16) {
                            Button(action: {
                                showingImageSource = true
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: "photo.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.blue)
                                    
                                    Text("Add Photo")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 80)
                                .background(Color.blue.opacity(0.1))
                                .foregroundColor(.blue)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                                )
                            }
                            
                            Button(action: {
                                showingDocumentPicker = true
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: "doc.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.green)
                                    
                                    Text("Add Document")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 80)
                                .background(Color.green.opacity(0.1))
                                .foregroundColor(.green)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.green.opacity(0.3), lineWidth: 1)
                                )
                            }
                        }
                        
                        // Selected files preview
                        if !selectedFiles.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(selectedFiles) { file in
                                        SelectedFileCard(file: file) {
                                            removeFile(file)
                                        }
                                    }
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                    }
                    .padding(20)
                    .background(Color(.systemBackground))
                    .cornerRadius(16)
                    .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
                    
                    // CREDENTIAL INFORMATION
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Credential Information")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 16) {
                            CustomTextField(title: "Title *", text: $title, placeholder: "e.g., Driver's License, Certificate...")
                            
                            CustomTextField(title: "Description", text: $description, placeholder: "Optional description...", isMultiline: true)
                            
                            CustomTextField(title: "Issuing Organization", text: $issuingOrganization, placeholder: "e.g., DMV, University...")
                        }
                    }
                    .padding(20)
                    .background(Color(.systemBackground))
                    .cornerRadius(16)
                    .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
                    
                    // DATES
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Important Dates")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 16) {
                            DatePickerRow(title: "Issue Date", date: $issueDate, isOptional: true)
                            DatePickerRow(title: "Expiry Date", date: $expiryDate, isOptional: true)
                        }
                    }
                    .padding(20)
                    .background(Color(.systemBackground))
                    .cornerRadius(16)
                    .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
                    
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundColor(.red)
                            .padding()
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Credential")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task { await saveCredentials() }
                    }
                    .disabled(title.isEmpty || selectedFiles.isEmpty || isLoading)
                    .fontWeight(.semibold)
                }
            }
            .confirmationDialog("Select Image Source", isPresented: $showingImageSource) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Camera") {
                        imageSourceType = .camera
                        showingImagePicker = true
                    }
                }
                Button("Photo Library") {
                    imageSourceType = .photoLibrary
                    showingImagePicker = true
                }
                Button("Cancel", role: .cancel) { }
            }
            .sheet(isPresented: $showingDocumentPicker) {
                MultipleDocumentPicker { urls in
                    addDocuments(urls)
                }
            }
            .sheet(isPresented: $showingImagePicker) {
                CredentialImagePicker(
                    selectedImage: $selectedImage,
                    sourceType: imageSourceType
                ) { image in
                    addImage(image)
                }
            }
            .overlay {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.1))
                }
            }
        }
    }
    
    private func addDocuments(_ urls: [URL]) {
        var failedFiles: [String] = []
        
        for url in urls {
            guard url.startAccessingSecurityScopedResource() else {
                failedFiles.append(url.lastPathComponent)
                continue
            }
            defer { url.stopAccessingSecurityScopedResource() }
            
            do {
                let data = try Data(contentsOf: url)
                let file = SelectedFile(
                    url: url,
                    name: url.lastPathComponent,
                    data: data,
                    type: .document(data)
                )
                selectedFiles.append(file)
            } catch {
                failedFiles.append(url.lastPathComponent)
            }
        }
        
        if !failedFiles.isEmpty {
            errorMessage = "Failed to load: \(failedFiles.joined(separator: ", "))"
        }
    }
    
    private func addImage(_ image: UIImage) {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            errorMessage = "Failed to process image"
            return
        }
        
        let fileName = "credential_image_\(Date().timeIntervalSince1970).jpg"
        let file = SelectedFile(
            url: URL(fileURLWithPath: fileName),
            name: fileName,
            data: imageData,
            type: .image(image)
        )
        selectedFiles.append(file)
        selectedImage = nil // Clear the temp image
    }
    
    private func removeFile(_ file: SelectedFile) {
        selectedFiles.removeAll { $0.id == file.id }
    }
    
    private func saveCredentials() async {
        guard !title.isEmpty else {
            errorMessage = "Please enter a title"
            return
        }
        
        guard !selectedFiles.isEmpty else {
            errorMessage = "Please select at least one file"
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        var uploadedCredentials: [Credential] = []
        var failedUploads: [String] = []
        
        for (index, file) in selectedFiles.enumerated() {
            do {
                let credentialTitle = selectedFiles.count > 1 ? 
                    "\(title) (\(index + 1))" : title
                
                let fileType = credentialsService.getFileType(from: file.name)
                
                let newCredential = try await credentialsService.uploadCredential(
                    userId: userId,
                    title: credentialTitle,
                    description: description.isEmpty ? nil : description,
                    fileData: file.data,
                    fileName: file.name,
                    fileType: fileType,
                    issueDate: issueDate,
                    expiryDate: expiryDate,
                    issuingOrganization: issuingOrganization.isEmpty ? nil : issuingOrganization
                )
                
                uploadedCredentials.append(newCredential)
                
            } catch {
                failedUploads.append(file.name)
            }
        }
        
        await MainActor.run {
            if !uploadedCredentials.isEmpty {
                // Return the first credential for compatibility
                onComplete(uploadedCredentials.first!)
                
                if failedUploads.isEmpty {
                    dismiss()
                } else {
                    errorMessage = "Failed to upload: \(failedUploads.joined(separator: ", "))"
                }
            } else {
                errorMessage = "Failed to upload all files"
            }
        }
    }

}

struct CustomTextField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    let isMultiline: Bool
    
    init(title: String, text: Binding<String>, placeholder: String, isMultiline: Bool = false) {
        self.title = title
        self._text = text
        self.placeholder = placeholder
        self.isMultiline = isMultiline
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            if isMultiline {
                TextField(placeholder, text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            } else {
                TextField(placeholder, text: $text)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
        }
    }
}

struct DatePickerRow: View {
    let title: String
    @Binding var date: Date?
    let isOptional: Bool
    
    @State private var hasDate = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                if isOptional {
                    Toggle("", isOn: $hasDate)
                        .labelsHidden()
                }
                
                Spacer()
            }
            
            if hasDate || !isOptional {
                DatePicker(
                    "",
                    selection: Binding(
                        get: { date ?? Date() },
                        set: { date = $0 }
                    ),
                    displayedComponents: .date
                )
                .datePickerStyle(CompactDatePickerStyle())
                .labelsHidden()
            }
        }
        .onChange(of: hasDate) { newValue in
            if !newValue {
                date = nil
            } else if date == nil {
                date = Date()
            }
        }
    }
}

struct SelectedFileCard: View {
    let file: SelectedFile
    let onRemove: () -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                // File preview
                Group {
                    switch file.type {
                    case .image(let image):
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 80, height: 80)
                            .clipped()
                    case .document(_):
                        VStack(spacing: 4) {
                            Image(systemName: getFileIcon(from: file.name))
                                .font(.system(size: 24))
                                .foregroundColor(.blue)
                            
                            Text(file.name.prefix(10) + (file.name.count > 10 ? "..." : ""))
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        .frame(width: 80, height: 80)
                        .background(Color(.systemGray6))
                    }
                }
                .cornerRadius(8)
                
                // Remove button
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.red)
                        .background(Color.white, in: Circle())
                }
                .offset(x: 6, y: -6)
            }
            
            Text(file.name)
                .font(.caption2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 80)
        }
    }
    
    private func getFileIcon(from fileName: String) -> String {
        let fileExtension = String(fileName.split(separator: ".").last ?? "").lowercased()
        switch fileExtension {
        case "pdf": return "doc.fill"
        case "jpg", "jpeg", "png", "gif": return "photo.fill"
        case "doc", "docx": return "doc.text.fill"
        case "xls", "xlsx": return "tablecells.fill"
        case "ppt", "pptx": return "slider.horizontal.3"
        default: return "doc.fill"
        }
    }
}

struct MultipleDocumentPicker: UIViewControllerRepresentable {
    let onFilesSelected: ([URL]) -> Void
    
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [
            .pdf,
            .image,
            .jpeg,
            .png,
            UTType(filenameExtension: "doc") ?? .data,
            UTType(filenameExtension: "docx") ?? .data,
            UTType(filenameExtension: "xls") ?? .data,
            UTType(filenameExtension: "xlsx") ?? .data,
            UTType(filenameExtension: "ppt") ?? .data,
            UTType(filenameExtension: "pptx") ?? .data
        ])
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = true
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: MultipleDocumentPicker
        
        init(_ parent: MultipleDocumentPicker) {
            self.parent = parent
        }
        
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.onFilesSelected(urls)
        }
    }
}

struct CredentialImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    let sourceType: UIImagePickerController.SourceType
    let onImageSelected: (UIImage) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = sourceType
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CredentialImagePicker
        
        init(_ parent: CredentialImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
                parent.onImageSelected(image)
            }
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
} 