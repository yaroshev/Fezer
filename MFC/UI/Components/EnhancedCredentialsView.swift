import SwiftUI
import QuickLook
import PDFKit

struct EnhancedCredentialsView: View {
    let userId: UUID
    let isReadOnly: Bool
    let currentUserId: UUID?
    
    @State private var credentials: [Credential] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingAddCredential = false
    @State private var selectedCredential: Credential?
    @State private var showingCredentialDetail = false
    
    @StateObject private var credentialsService = CredentialsService.shared
    
    init(userId: UUID, isReadOnly: Bool = false, currentUserId: UUID? = nil) {
        self.userId = userId
        self.isReadOnly = isReadOnly
        self.currentUserId = currentUserId
    }
    
    // Determine if this is the user's own credentials or admin viewing
    private var isViewingOwnCredentials: Bool {
        return currentUserId == userId
    }
    
    // Show add button only if user is viewing their own credentials or admin viewing their own
    private var showAddButton: Bool {
        return !isReadOnly && isViewingOwnCredentials
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with Add Button (conditionally shown)
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "doc.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 16, weight: .medium))
                    
                    Text("Credentials")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    if !credentials.isEmpty {
                        Text("(\(credentials.count))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                if showAddButton {
                Button(action: {
                    showingAddCredential = true
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("Add")
                    }
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
                    }
                } else if isReadOnly && !isViewingOwnCredentials {
                    HStack(spacing: 4) {
                        Image(systemName: "eye.fill")
                        Text("View Only")
                    }
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(6)
                }
            }
            .padding(.horizontal, 20)
            
            // Credentials Content
            if isLoading {
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                    ProgressView()
                        Text("Loading credentials...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                        .padding(.vertical, 40)
                    Spacer()
                }
            } else if credentials.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: isViewingOwnCredentials ? "doc.badge.plus" : "doc.text")
                        .font(.system(size: 40))
                        .foregroundColor(.gray)
                    
                    Text(isViewingOwnCredentials ? "No credentials added yet" : "No credentials found")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if showAddButton {
                    Button("Add Your First Credential") {
                        showingAddCredential = true
                    }
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(credentials) { credential in
                            CredentialCardView(
                                credential: credential,
                                isReadOnly: isReadOnly,
                                onTap: {
                                selectedCredential = credential
                                showingCredentialDetail = true
                            }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            
            if let errorMessage = errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                }
                    .padding(.horizontal, 20)
            }
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
        .padding(.horizontal, 16)
        .sheet(isPresented: $showingAddCredential) {
            EnhancedAddCredentialSheet(userId: userId) { newCredential in
                credentials.append(newCredential)
            }
        }
        .sheet(isPresented: $showingCredentialDetail) {
            if let credential = selectedCredential {
                CredentialDetailView(
                    credential: credential,
                    isReadOnly: isReadOnly,
                    canEdit: isViewingOwnCredentials,
                    onUpdate: {
                    Task {
                        await loadCredentials()
                    }
                }
                )
            }
        }
        .task {
            await loadCredentials()
        }
        .refreshable {
            await loadCredentials()
        }
    }
    
    private func loadCredentials() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let fetchedCredentials = try await credentialsService.fetchUserCredentials(userId: userId)
            await MainActor.run {
                credentials = fetchedCredentials
                errorMessage = nil
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load credentials: \(error.localizedDescription)"
            }
        }
    }
}

struct CredentialCardView: View {
    let credential: Credential
    let isReadOnly: Bool
    let onTap: () -> Void
    
    init(credential: Credential, isReadOnly: Bool = false, onTap: @escaping () -> Void) {
        self.credential = credential
        self.isReadOnly = isReadOnly
        self.onTap = onTap
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // File Icon with Status Badge
            ZStack(alignment: .topTrailing) {
                Image(systemName: credential.fileTypeIcon)
                    .font(.system(size: 32))
                    .foregroundColor(.blue)
                    .frame(width: 60, height: 60)
                    .background(Color.blue.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Status Badge
                if let _ = credential.expiryDate {
                    Circle()
                        .fill(Color(credential.statusColor))
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .stroke(Color.white, lineWidth: 2)
                        )
                        .offset(x: 4, y: -4)
                }
                
                // Read-only indicator
                if isReadOnly {
                    Image(systemName: "eye.fill")
                        .font(.caption)
                        .foregroundColor(.white)
                        .background(Circle().fill(Color.blue))
                        .frame(width: 20, height: 20)
                        .offset(x: -4, y: 4)
                }
            }
            
            // Credential Info
            VStack(spacing: 4) {
                Text(credential.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                if let org = credential.issuingOrganization, !org.isEmpty {
                    Text(org)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                if let expiryDate = credential.expiryDate {
                    Text("Expires \(formatDate(expiryDate))")
                        .font(.caption)
                        .foregroundColor(Color(credential.statusColor))
                        .fontWeight(.medium)
                } else {
                    Text("No expiry date")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // File size info
                if let fileSize = credential.fileSize {
                    Text(credential.formattedFileSize)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(width: 130)
        .padding(16)
        .background(Color(.systemBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    isReadOnly ? Color.blue.opacity(0.3) : Color(.systemGray5), 
                    lineWidth: isReadOnly ? 2 : 1
                )
        )
        .cornerRadius(16)
        .onTapGesture {
            onTap()
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: date)
    }
}

struct CredentialDetailView: View {
    let credential: Credential
    let isReadOnly: Bool
    let canEdit: Bool
    let onUpdate: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var credentialsService = CredentialsService.shared
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingDeleteAlert = false
    @State private var showingQuickLook = false
    @State private var fileURL: URL?
    @State private var fileData: Data?
    @State private var previewImage: UIImage?
    
    init(credential: Credential, isReadOnly: Bool = false, canEdit: Bool = true, onUpdate: @escaping () -> Void) {
        self.credential = credential
        self.isReadOnly = isReadOnly
        self.canEdit = canEdit
        self.onUpdate = onUpdate
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header with file icon and basic info
                    headerSection
                    
                    // Preview section
                    previewSection
                    
                    // Credential details
                    detailsSection
                    
                    // Action buttons
                    if canEdit && !isReadOnly {
                        actionButtonsSection
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(credential.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                if canEdit && !isReadOnly {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Delete") {
                            showingDeleteAlert = true
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            .overlay {
                if isLoading {
                    ProgressView("Loading...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.1))
                }
            }
        }
        .task {
            await loadFileData()
        }
        .alert("Delete Credential", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task { await deleteCredential() }
            }
        } message: {
            Text("Are you sure you want to delete this credential? This action cannot be undone.")
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .quickLookPreview($fileURL)
    }
    
    // MARK: - View Sections
    
    private var headerSection: some View {
        HStack(spacing: 16) {
            // File type icon
            Image(systemName: credential.fileTypeIcon)
                .font(.system(size: 40))
                .foregroundColor(.blue)
                .frame(width: 60, height: 60)
                .background(Color.blue.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(credential.fileName)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(credential.fileType.uppercased())
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.2))
                    .cornerRadius(4)
                
                if let fileSize = credential.fileSize {
                    Text(credential.formattedFileSize)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Status indicator
            if let expiryDate = credential.expiryDate {
                VStack {
                    Circle()
                        .fill(Color(credential.statusColor))
                        .frame(width: 12, height: 12)
                    
                    Text(credential.statusText)
                        .font(.caption2)
                        .foregroundColor(Color(credential.statusColor))
                        .fontWeight(.medium)
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview")
                .font(.headline)
                .fontWeight(.semibold)
            
                                if let previewImage = previewImage {
                // Image preview
                                    Image(uiImage: previewImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 300)
                                        .cornerRadius(12)
                    .onTapGesture {
                        showingQuickLook = true
                    }
                                } else {
                // Generic file preview
                VStack(spacing: 16) {
                                        Image(systemName: credential.fileTypeIcon)
                                            .font(.system(size: 60))
                                            .foregroundColor(.blue)
                    
                    VStack(spacing: 4) {
                        Text("Tap to preview")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Text(credential.fileName)
                                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                                    }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .background(Color(.systemGray6))
                                    .cornerRadius(12)
                .onTapGesture {
                    showingQuickLook = true
                                }
                            }
                        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Details")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 0) {
                            if let description = credential.description, !description.isEmpty {
                    CredentialDetailRow(label: "Description", value: description)
                }
                
                        CredentialDetailRow(label: "File Name", value: credential.fileName)
                        CredentialDetailRow(label: "File Type", value: credential.fileType.uppercased())
                
                if let fileSize = credential.fileSize {
                        CredentialDetailRow(label: "File Size", value: credential.formattedFileSize)
                }
                        
                        if let org = credential.issuingOrganization, !org.isEmpty {
                            CredentialDetailRow(label: "Issued By", value: org)
                        }
                        
                        if let issueDate = credential.issueDate {
                            CredentialDetailRow(label: "Issue Date", value: formatDate(issueDate))
                        }
                        
                        if let expiryDate = credential.expiryDate {
                            CredentialDetailRow(label: "Expiry Date", value: formatDate(expiryDate))
                            
                            HStack {
                                Text("Status:")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                Text(credential.statusText)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(Color(credential.statusColor))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(credential.statusColor).opacity(0.1))
                                    .cornerRadius(6)
                        
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                
                CredentialDetailRow(label: "Created", value: formatDate(credential.createdAt))
                        }
                    }
                    .padding(20)
        .background(Color(.systemBackground))
                    .cornerRadius(12)
    }
                    
    private var actionButtonsSection: some View {
                    VStack(spacing: 12) {
                        Button(action: {
                            showingQuickLook = true
                        }) {
                            HStack {
                                Image(systemName: "eye.fill")
                    Text("View Document")
                            }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                .padding(16)
                            .background(Color.blue)
                            .cornerRadius(12)
                        }
                        .disabled(fileURL == nil)
                        
                        Button(action: {
                            showingDeleteAlert = true
                        }) {
                            HStack {
                                Image(systemName: "trash.fill")
                                Text("Delete Credential")
                            }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                .padding(16)
                            .background(Color.red)
                            .cornerRadius(12)
                        }
                    }
    }
    
    // MARK: - Actions
    
    private func loadFileData() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Get file URL and data
            let url = try await credentialsService.getCredentialFileURL(filePath: credential.filePath)
            let data = try await credentialsService.downloadCredentialFile(filePath: credential.filePath)
            
            await MainActor.run {
                self.fileURL = url
                self.fileData = data
                
                // If it's an image, create UIImage for preview
                if ["jpg", "jpeg", "png", "gif", "tiff", "bmp"].contains(credential.fileType.lowercased()) {
                    self.previewImage = UIImage(data: data)
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load file: \(error.localizedDescription)"
            }
        }
    }
    
    private func deleteCredential() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            try await credentialsService.deleteCredential(credentialId: credential.id)
            await MainActor.run {
                onUpdate()
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to delete credential: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

struct CredentialDetailRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: 100, alignment: .leading)
            
            Text(value)
                .font(.subheadline)
                .foregroundColor(.primary)
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }
}

struct PDFPreviewView: UIViewRepresentable {
    let data: Data
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .vertical
        
        if let document = PDFDocument(data: data) {
            pdfView.document = document
        }
        
        return pdfView
    }
    
    func updateUIView(_ pdfView: PDFView, context: Context) {
        // No updates needed
    }
}

struct QuickLookView: UIViewControllerRepresentable {
    let url: URL
    
    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }
    
    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
        // No updates needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, QLPreviewControllerDataSource {
        let parent: QuickLookView
        
        init(_ parent: QuickLookView) {
            self.parent = parent
        }
        
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            return 1
        }
        
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            return parent.url as QLPreviewItem
        }
    }
} 

