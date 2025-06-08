import SwiftUI

// MARK: - Empty Drawings View

struct EmptyDrawingsView: View {
    let canAdd: Bool
    let onAdd: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Technical Drawings")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Text("Upload project blueprints, technical drawings, and documentation. Supported formats: PDF, JPEG, PNG, WebP")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            if canAdd {
                Button {
                    onAdd()
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                        Text("Upload First Drawing")
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.blue)
                    .cornerRadius(12)
                }
                .padding(.top, 8)
            }
        }
        .padding(.vertical, 40)
    }
}

// MARK: - Drawing Card

struct DrawingCard: View {
    let drawing: ProjectDrawing
    let onTap: () -> Void
    let onDelete: (() -> Void)?
    
    @State private var showingDeleteAlert = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // File Type Icon and Actions
            HStack {
                fileTypeIcon
                    .font(.title2)
                    .foregroundColor(fileTypeColor)
                
                Spacer()
                
                if let onDelete = onDelete {
                    Button {
                        showingDeleteAlert = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            
            // Drawing Info
            VStack(alignment: .leading, spacing: 6) {
                Text(drawing.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                
                if let description = drawing.description {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    Text(drawing.fileExtension)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(fileTypeColor)
                        .cornerRadius(4)
                    
                    Text(drawing.formattedFileSize)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Upload Date
            Text(drawing.createdAt.formatted(date: .abbreviated, time: .omitted))
                .font(.caption2)
                .foregroundColor(Color(UIColor.tertiaryLabel))
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
        .alert("Delete Drawing", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                onDelete?()
            }
        } message: {
            Text("Are you sure you want to delete this drawing? This action cannot be undone.")
        }
    }
    
    private var fileTypeIcon: Image {
        if drawing.isPDF {
            return Image(systemName: "doc.text.fill")
        } else if drawing.isImage {
            return Image(systemName: "photo.fill")
        } else {
            return Image(systemName: "doc.fill")
        }
    }
    
    private var fileTypeColor: Color {
        if drawing.isPDF {
            return .red
        } else if drawing.isImage {
            return .blue
        } else {
            return .gray
        }
    }
}

// MARK: - Drawing Detail View

struct DrawingDetailView: View {
    let drawing: ProjectDrawing
    @StateObject private var drawingManager = ProjectDrawingManager()
    @Environment(\.dismiss) private var dismiss
    @State private var showingShareSheet = false
    @State private var fileURL: URL?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Drawing Preview
                    drawingPreview
                    
                    // Drawing Information
                    drawingInfo
                    
                    // Actions
                    actionButtons
                }
                .padding(20)
            }
            .navigationTitle(drawing.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            downloadAndShare()
                        } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        
                        Button {
                            downloadFile()
                        } label: {
                            Label("Download", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = fileURL {
                    ShareSheet(activityItems: [url])
                }
            }
            .alert("Error", isPresented: $drawingManager.showError) {
                Button("OK") {
                    drawingManager.clearError()
                }
            } message: {
                Text(drawingManager.errorMessage ?? "An error occurred")
            }
        }
    }
    
    private var drawingPreview: some View {
        VStack(spacing: 12) {
            if drawing.isImage {
                AsyncImageWithURLLoader(drawing: drawing, drawingManager: drawingManager)
                    .frame(maxHeight: 300)
                    .cornerRadius(12)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: drawing.isPDF ? "doc.text.fill" : "doc.fill")
                        .font(.system(size: 60))
                        .foregroundColor(drawing.isPDF ? .red : .gray)
                    
                    Text(drawing.isPDF ? "PDF Document" : "Document")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Tap to download and view")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .contentShape(Rectangle())
                .onTapGesture {
                    downloadFile()
                }
            }
        }
    }
    
    private var drawingInfo: some View {
        VStack(spacing: 16) {
            InfoRow1(title: "File Name", value: drawing.fileName)
            InfoRow1(title: "File Size", value: drawing.formattedFileSize)
            InfoRow1(title: "File Type", value: drawing.fileType)
            InfoRow1(title: "Uploaded", value: drawing.createdAt.formatted(date: .abbreviated, time: .shortened))
            
            if let description = drawing.description {
                InfoRow1(title: "Description", value: description)
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                downloadFile()
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.down")
                    Text("Download")
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue)
                .cornerRadius(12)
            }
            
            Button {
                downloadAndShare()
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share")
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
            }
        }
    }
    
    private func downloadFile() {
        Task {
            if let data = await drawingManager.downloadFile(for: drawing) {
                // Save to Documents directory
                let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let fileURL = documentsPath.appendingPathComponent(drawing.fileName)
                
                do {
                    try data.write(to: fileURL)
                    self.fileURL = fileURL
                    
                    // Open file with system viewer
                    DispatchQueue.main.async {
                        if UIApplication.shared.canOpenURL(fileURL) {
                            UIApplication.shared.open(fileURL)
                        }
                    }
                } catch {
                    drawingManager.errorMessage = "Failed to save file: \(error.localizedDescription)"
                    drawingManager.showError = true
                }
            }
        }
    }
    
    private func downloadAndShare() {
        Task {
            if let data = await drawingManager.downloadFile(for: drawing) {
                let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let fileURL = documentsPath.appendingPathComponent(drawing.fileName)
                
                do {
                    try data.write(to: fileURL)
                    self.fileURL = fileURL
                    showingShareSheet = true
                } catch {
                    drawingManager.errorMessage = "Failed to prepare file for sharing: \(error.localizedDescription)"
                    drawingManager.showError = true
                }
            }
        }
    }
}

// MARK: - Info Row

struct InfoRow1: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Async Image Loader for Drawings

struct AsyncImageWithURLLoader: View {
    let drawing: ProjectDrawing
    let drawingManager: ProjectDrawingManager
    @State private var imageURL: URL?
    @State private var isLoading = true
    
    var body: some View {
        Group {
            if let url = imageURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    case .failure(_):
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .aspectRatio(4/3, contentMode: .fit)
                            .overlay(
                                VStack {
                                    Image(systemName: "exclamationmark.triangle")
                                        .font(.title2)
                                        .foregroundColor(.secondary)
                                    Text("Failed to load image")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            )
                    case .empty:
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .aspectRatio(4/3, contentMode: .fit)
                            .overlay(
                                ProgressView()
                            )
                    @unknown default:
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .aspectRatio(4/3, contentMode: .fit)
                    }
                }
            } else if isLoading {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray5))
                    .aspectRatio(4/3, contentMode: .fit)
                    .overlay(
                        ProgressView()
                    )
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray5))
                    .aspectRatio(4/3, contentMode: .fit)
                    .overlay(
                        VStack {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text("Failed to load image")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    )
            }
        }
        .task {
            await loadImageURL()
        }
    }
    
    private func loadImageURL() async {
        isLoading = true
        imageURL = await drawingManager.getFileURL(for: drawing)
        isLoading = false
    }
} 
