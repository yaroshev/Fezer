import SwiftUI

struct TaskPhotoUploadView: View {
    let projectId: UUID
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = ProjectTaskManager.shared
    
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var selectedImage: UIImage?
    @State private var showImagePicker = false
    @State private var showCamera = false
    @State private var showImageSourceSelection = false
    @State private var isUploading = false
    
    private var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedImage != nil
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("Upload Task Photo")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Add a reference photo to create tasks and track progress")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding(.top, 20)
                    
                    // Image Selection
                    imageSelectionSection
                    
                    // Form Fields
                    formFieldsSection
                    
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("Add Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Upload") {
                        uploadPhoto()
                    }
                    .disabled(!isFormValid || isUploading)
                    .fontWeight(.semibold)
                }
            }
            .overlay {
                if isUploading {
                    uploadingOverlay
                }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraImagePicker(sourceType: .camera) { image in
                selectedImage = image
            }
        }
        .sheet(isPresented: $showImagePicker) {
            CameraImagePicker(sourceType: .photoLibrary) { image in
                selectedImage = image
            }
        }
        .actionSheet(isPresented: $showImageSourceSelection) {
            ActionSheet(
                title: Text("Select Photo"),
                message: Text("Choose how you'd like to add a photo"),
                buttons: [
                    .default(Text("Take Photo")) {
                        showCamera = true
                    },
                    .default(Text("Choose from Library")) {
                        showImagePicker = true
                    },
                    .cancel()
                ]
            )
        }
    }
    
    // MARK: - Image Selection Section
    private var imageSelectionSection: some View {
        VStack(spacing: 16) {
            if let selectedImage = selectedImage {
                // Show selected image
                Image(uiImage: selectedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 200)
                    .clipped()
                    .cornerRadius(12)
                
                Button("Change Photo") {
                    showImageSourceSelection = true
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            } else {
                // Photo selection placeholder
                Button {
                    showImageSourceSelection = true
                } label: {
                    VStack(spacing: 16) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 48))
                            .foregroundColor(.blue)
                        
                        Text("Select Photo")
                            .font(.headline)
                            .fontWeight(.medium)
                            .foregroundColor(.blue)
                        
                        Text("Take a photo or choose from library")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.blue, style: StrokeStyle(lineWidth: 2, dash: [10, 5]))
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    // MARK: - Form Fields Section
    private var formFieldsSection: some View {
        VStack(spacing: 20) {
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Label("Photo Title", systemImage: "textformat")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Enter a descriptive title", text: $title)
                    .textFieldStyle(CustomTextFieldStyle())
                    .autocapitalization(.words)
            }
            
            // Description
            VStack(alignment: .leading, spacing: 8) {
                Label("Description (Optional)", systemImage: "text.alignleft")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                TextField("Add details about this photo", text: $description, axis: .vertical)
                    .textFieldStyle(CustomTextFieldStyle())
                    .lineLimit(3...6)
                    .autocapitalization(.sentences)
            }
        }
    }
    
    // MARK: - Uploading Overlay
    private var uploadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
                
                Text("Uploading photo...")
                    .font(.headline)
                    .foregroundColor(.white)
            }
            .padding(32)
            .background(Color.black.opacity(0.8))
            .cornerRadius(16)
        }
    }
    
    // MARK: - Actions
    private func uploadPhoto() {
        guard let image = selectedImage,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        isUploading = true
        
        Task {
            let success = await taskManager.uploadTaskPhoto(
                for: projectId,
                title: trimmedTitle,
                description: trimmedDescription.isEmpty ? nil : trimmedDescription,
                image: image
            )
            
            await MainActor.run {
                isUploading = false
                
                if success {
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    TaskPhotoUploadView(projectId: UUID())
} 