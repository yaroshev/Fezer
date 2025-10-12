import SwiftUI
import UniformTypeIdentifiers

struct CredentialRowView: View {
    let credential: Credential
    let onDelete: () -> Void
    let onView: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // File Type Icon
            Image(systemName: credential.fileTypeIcon)
                .foregroundColor(.blue)
                .frame(width: 24, height: 24)
            
            // Credential Details
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(credential.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    // Status Badge
                    if let expiryDate = credential.expiryDate {
                        Text(credential.statusText)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color(credential.statusColor))
                            .cornerRadius(4)
                    }
                }
                
                if let description = credential.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    Text(credential.fileName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text(credential.formattedFileSize)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let issueDate = credential.issueDate {
                    Text("Issued: \(formatDate(issueDate))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let expiryDate = credential.expiryDate {
                    Text("Expires: \(formatDate(expiryDate))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let org = credential.issuingOrganization, !org.isEmpty {
                    Text("By: \(org)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // View Button
            Button(action: onView) {
                Image(systemName: "eye")
                    .foregroundColor(.blue)
                    .font(.title3)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", role: .destructive) {
                onDelete()
            }
            
            Button("View") {
                onView()
            }
            .tint(.blue)
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

struct AddCredentialSheet: View {
    let userId: UUID
    let onComplete: (Credential) -> Void
    
    @StateObject private var credentialsService = CredentialsService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var issuingOrganization = ""
    @State private var issueDate: Date?
    @State private var expiryDate: Date?
    @State private var selectedFileURL: URL?
    @State private var selectedFileName = ""
    @State private var showingDocumentPicker = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            Form {
                Section("Credential Information") {
                    TextField("Title", text: $title)
                    TextField("Description (Optional)", text: $description, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Issuing Organization (Optional)", text: $issuingOrganization)
                }
                
                Section("Dates") {
                    DatePicker(
                        "Issue Date (Optional)",
                        selection: Binding(
                            get: { issueDate ?? Date() },
                            set: { issueDate = $0 }
                        ),
                        displayedComponents: .date
                    )
                    .datePickerStyle(CompactDatePickerStyle())
                    
                    DatePicker(
                        "Expiry Date (Optional)",
                        selection: Binding(
                            get: { expiryDate ?? Date() },
                            set: { expiryDate = $0 }
                        ),
                        displayedComponents: .date
                    )
                    .datePickerStyle(CompactDatePickerStyle())
                }
                
                Section("Document") {
                    if selectedFileURL == nil {
                        Button("Select Document") {
                            showingDocumentPicker = true
                        }
                        .foregroundColor(.blue)
                    } else {
                        HStack {
                            Image(systemName: "doc.fill")
                                .foregroundColor(.blue)
                            Text(selectedFileName)
                                .font(.subheadline)
                            Spacer()
                            Button("Change") {
                                showingDocumentPicker = true
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                }
                
                if let errorMessage = errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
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
                        Task { await saveCredential() }
                    }
                    .disabled(title.isEmpty || selectedFileURL == nil || isLoading)
                }
            }
            .overlay {
                if isLoading {
                    ProgressView("Uploading...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.1))
                }
            }
        }
        .fileImporter(
            isPresented: $showingDocumentPicker,
            allowedContentTypes: [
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
            ],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    selectedFileURL = url
                    selectedFileName = url.lastPathComponent
                }
            case .failure(let error):
                errorMessage = "Failed to select file: \(error.localizedDescription)"
            }
        }
    }
    
    private func saveCredential() async {
        guard let fileURL = selectedFileURL else {
            errorMessage = "Please select a document"
            return
        }
        
        guard credentialsService.validateCredentialTitle(title) else {
            errorMessage = "Please enter a valid title"
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Start accessing security-scoped resource
            guard fileURL.startAccessingSecurityScopedResource() else {
                errorMessage = "Cannot access selected file"
                return
            }
            
            defer {
                fileURL.stopAccessingSecurityScopedResource()
            }
            
            // Read file data
            let fileData = try Data(contentsOf: fileURL)
            let fileName = fileURL.lastPathComponent
            let fileType = credentialsService.getFileType(from: fileName)
            
            // Upload credential
            let credential = try await credentialsService.uploadCredential(
                userId: userId,
                title: title,
                description: description.isEmpty ? nil : description,
                fileData: fileData,
                fileName: fileName,
                fileType: fileType,
                issueDate: issueDate,
                expiryDate: expiryDate,
                issuingOrganization: issuingOrganization.isEmpty ? nil : issuingOrganization
            )
            
            await MainActor.run {
                onComplete(credential)
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
} 