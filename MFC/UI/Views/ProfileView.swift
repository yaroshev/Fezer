import SwiftUI
import UIKit

struct ProfileView: View {
    let user: User
    @StateObject private var profileService = ProfileService.shared
    private var authManager: AuthManager { AuthManager.shared }
    
    @State private var profileUser: User
    @State private var isEditing = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    // Editable fields
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var phoneNumber = ""
    @State private var bio = ""
    @State private var department = ""
    @State private var position = ""
    @State private var dateOfBirth: Date?
    
    // Avatar upload
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingImageSource = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingAvatar = false
    
    init(user: User) {
        self.user = user
        _profileUser = State(initialValue: user)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Profile Header with Avatar
                    VStack(spacing: 15) {
                        ZStack {
                            // Avatar display
                            if let selectedImage = selectedImage {
                                Image(uiImage: selectedImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 120, height: 120)
                                    .clipShape(Circle())
                            } else {
                                AsyncImageView(
                                    url: profileUser.fullAvatarUrl,
                                    size: 120,
                                    cornerRadius: 60
                                )
                            }
                            
                            // Upload overlay
                            if isEditing {
                                Circle()
                                    .fill(Color.black.opacity(0.3))
                                    .frame(width: 120, height: 120)
                                    .overlay(
                                        VStack {
                                            if isUploadingAvatar {
                                                ProgressView()
                                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            } else {
                                                Image(systemName: "camera.fill")
                                                    .font(.title2)
                                                    .foregroundColor(.white)
                                                Text("Edit")
                                                    .font(.caption)
                                                    .foregroundColor(.white)
                                            }
                                        }
                                    )
                                    .onTapGesture {
                                        showingImageSource = true
                                    }
                            }
                        }
                        
                        Text(profileUser.displayName)
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text(profileUser.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text(profileUser.role.displayName)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(roleColor.opacity(0.2))
                            )
                            .foregroundColor(roleColor)
                    }
                    .padding()
                    
                    // Profile Information Section
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Profile Information")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        VStack(spacing: 0) {
                            ProfileInfoRow(
                                icon: "person.fill",
                                title: "First Name",
                                value: profileUser.firstName ?? "",
                                isEditing: isEditing,
                                textBinding: $firstName
                            )
                            
                            Divider()
                                .padding(.leading, 50)
                            
                            ProfileInfoRow(
                                icon: "person.fill",
                                title: "Last Name",
                                value: profileUser.lastName ?? "",
                                isEditing: isEditing,
                                textBinding: $lastName
                            )
                            
                            Divider()
                                .padding(.leading, 50)
                            
                            ProfileInfoRow(
                                icon: "envelope.fill",
                                title: "Email",
                                value: profileUser.email,
                                isEditing: false
                            )
                            
                            Divider()
                                .padding(.leading, 50)
                            
                            ProfileInfoRow(
                                icon: "phone.fill",
                                title: "Phone",
                                value: profileUser.phoneNumber ?? "",
                                isEditing: isEditing,
                                textBinding: $phoneNumber
                            )
                            
                            if isEditing {
                                Divider()
                                    .padding(.leading, 50)
                                
                                ProfileDateRow(
                                    icon: "calendar",
                                    title: "Date of Birth",
                                    date: $dateOfBirth
                                )
                                
                                Divider()
                                    .padding(.leading, 50)
                                
                                ProfileInfoRow(
                                    icon: "building.2.fill",
                                    title: "Department",
                                    value: profileUser.department ?? "",
                                    isEditing: isEditing,
                                    textBinding: $department
                                )
                                
                                Divider()
                                    .padding(.leading, 50)
                                
                                ProfileInfoRow(
                                    icon: "briefcase.fill",
                                    title: "Position",
                                    value: profileUser.position ?? "",
                                    isEditing: isEditing,
                                    textBinding: $position
                                )
                                
                                Divider()
                                    .padding(.leading, 50)
                                
                                ProfileTextAreaRow(
                                    icon: "text.alignleft",
                                    title: "Bio",
                                    text: $bio
                                )
                            } else {
                                // Show additional info when not editing
                                if let dob = profileUser.dateOfBirth {
                                    Divider()
                                        .padding(.leading, 50)
                                    
                                    ProfileInfoRow(
                                        icon: "calendar",
                                        title: "Date of Birth",
                                        value: formatDate(dob),
                                        isEditing: false
                                    )
                                }
                                
                                if let department = profileUser.department, !department.isEmpty {
                                    Divider()
                                        .padding(.leading, 50)
                                    
                                    ProfileInfoRow(
                                        icon: "building.2.fill",
                                        title: "Department",
                                        value: department,
                                        isEditing: false
                                    )
                                }
                                
                                if let position = profileUser.position, !position.isEmpty {
                                    Divider()
                                        .padding(.leading, 50)
                                    
                                    ProfileInfoRow(
                                        icon: "briefcase.fill",
                                        title: "Position",
                                        value: position,
                                        isEditing: false
                                    )
                                }
                                
                                if let bio = profileUser.bio, !bio.isEmpty {
                                    Divider()
                                        .padding(.leading, 50)
                                    
                                    ProfileInfoRow(
                                        icon: "text.alignleft",
                                        title: "Bio",
                                        value: bio,
                                        isEditing: false
                                    )
                                }
                            }
                        }
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                    
                    // Messages
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                            .padding(.horizontal)
                    }
                    
                    if let successMessage = successMessage {
                        Text(successMessage)
                            .foregroundColor(.green)
                            .font(.caption)
                            .padding(.horizontal)
                    }
                }
            }
            .navigationTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Save" : "Edit") {
                        if isEditing {
                            Task {
                                await saveProfile()
                            }
                        } else {
                            startEditing()
                        }
                    }
                    .disabled(isLoading)
                }
            }
            .sheet(isPresented: $showingImagePicker) {
                ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
            }
            .confirmationDialog("Select Photo", isPresented: $showingImageSource, titleVisibility: .visible) {
                Button("Camera") {
                    imagePickerSourceType = .camera
                    showingImagePicker = true
                }
                
                Button("Photo Library") {
                    imagePickerSourceType = .photoLibrary
                    showingImagePicker = true
                }
                
                Button("Cancel", role: .cancel) { }
            }
            .onAppear {
                Task {
                    await loadProfile()
                }
            }
            .onChange(of: selectedImage) { image in
                if let image = image {
                    Task {
                        await uploadAvatar(image)
                    }
                }
            }
        }
    }
    
    private var roleColor: Color {
        switch profileUser.role {
        case .admin:
            return .blue
        case .client:
            return .green
        case .employee:
            return .orange
        }
    }
    
    // MARK: - Functions
    
    private func loadProfile() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedUser = try await profileService.fetchUserProfile(userId: user.id)
            
            await MainActor.run {
                profileUser = fetchedUser
                // Update auth manager with latest user data
                authManager.currentUser = fetchedUser
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load profile: \(error.localizedDescription)"
            }
        }
        
        isLoading = false
    }
    
    private func startEditing() {
        firstName = profileUser.firstName ?? ""
        lastName = profileUser.lastName ?? ""
        phoneNumber = profileUser.phoneNumber ?? ""
        bio = profileUser.bio ?? ""
        department = profileUser.department ?? ""
        position = profileUser.position ?? ""
        dateOfBirth = profileUser.dateOfBirth
        isEditing = true
        errorMessage = nil
        successMessage = nil
    }
    
    private func saveProfile() async {
        isLoading = true
        errorMessage = nil
        successMessage = nil
        
        do {
            try await profileService.updateProfile(
                userId: user.id,
                firstName: firstName.isEmpty ? nil : firstName,
                lastName: lastName.isEmpty ? nil : lastName,
                phoneNumber: phoneNumber.isEmpty ? nil : phoneNumber,
                dateOfBirth: dateOfBirth,
                bio: bio.isEmpty ? nil : bio,
                department: department.isEmpty ? nil : department,
                position: position.isEmpty ? nil : position
            )
            
            // Reload profile to get updated data
            await loadProfile()
            
            await MainActor.run {
                isEditing = false
                successMessage = "Profile updated successfully!"
                
                // Clear success message after 3 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    successMessage = nil
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to save profile: \(error.localizedDescription)"
            }
        }
        
        isLoading = false
    }
    
    private func uploadAvatar(_ image: UIImage) async {
        isUploadingAvatar = true
        errorMessage = nil
        
        do {
            let _ = try await profileService.uploadAvatar(userId: user.id, image: image)
            
            // Reload profile to get updated avatar URL
            await loadProfile()
            
            await MainActor.run {
                selectedImage = nil
                successMessage = "Avatar updated successfully!"
                
                // Clear success message after 3 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    successMessage = nil
                }
            }
        } catch {
            await MainActor.run {
                selectedImage = nil
                errorMessage = "Failed to upload avatar: \(error.localizedDescription)"
            }
        }
        
        isUploadingAvatar = false
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

struct ProfileInfoRow: View {
    let icon: String
    let title: String
    let value: String
    var isEditing: Bool = false
    var textBinding: Binding<String>? = nil
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.blue)
                .frame(width: 35)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                if isEditing, let binding = textBinding {
                    TextField("", text: binding)
                        .font(.body)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                } else {
                    Text(value.isEmpty ? "Not set" : value)
                        .font(.body)
                        .foregroundColor(value.isEmpty ? .secondary : .primary)
                }
            }
            
            Spacer()
        }
        .padding()
    }
}

struct ProfileDateRow: View {
    let icon: String
    let title: String
    @Binding var date: Date?
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.blue)
                .frame(width: 35)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                DatePicker("", selection: Binding<Date>(
                    get: { date ?? Date() },
                    set: { date = $0 }
                ), displayedComponents: .date)
                .datePickerStyle(CompactDatePickerStyle())
            }
            
            Spacer()
        }
        .padding()
    }
}

struct ProfileTextAreaRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.blue)
                .frame(width: 35)
                .padding(.top, 4)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                TextEditor(text: $text)
                    .frame(minHeight: 80)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            
            Spacer()
        }
        .padding()
    }
}

struct ProfileView_Previews: PreviewProvider {
    static var previews: some View {
        ProfileView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .client,
            phoneNumber: nil,
            avatarUrl: nil,
            dateOfBirth: nil,
            bio: nil,
            department: nil,
            position: nil
        ))
    }
} 
