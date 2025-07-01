import SwiftUI
import UIKit

struct ProfileView: View {
    let user: User
    @StateObject private var profileService = ProfileService.shared
    @StateObject private var phoneNumberService = PhoneNumberService.shared
    private var authManager: AuthManager { AuthManager.shared }
    
    @State private var profileUser: User
    @State private var isEditing = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    // Phone Numbers
    @State private var phoneNumbers: [PhoneNumber] = []
    @State private var showingAddPhoneSheet = false
    
    // Credentials - now handled by EnhancedCredentialsView
    
    // Editable fields
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var bio = ""
    @State private var department = ""
    @State private var position = ""
    @State private var companyName = ""
    @State private var dateOfBirth: Date?
    @State private var startDate: Date?
    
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
                VStack(spacing: 16) {
                    // Header Section
                    profileHeaderSection
                    
                    // Basic Information Section
                    basicInformationSection
                    
                    // Contact Information Section
                    contactInformationSection
                    
                    // Professional Information Section
                    professionalInformationSection
                    
                    // Credentials Section
                    credentialsSection
                }
                .padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .refreshable {
                await refreshProfile()
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Save" : "Edit") {
                        if isEditing {
                            Task { await saveProfile() }
                        } else {
                            startEditing()
                        }
                    }
                    .fontWeight(.medium)
                    .disabled(isLoading)
                }
                
                if isEditing {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") {
                            cancelEditing()
                        }
                        .fontWeight(.medium)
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
            await loadProfileData()
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Success", isPresented: .constant(successMessage != nil)) {
            Button("OK") { successMessage = nil }
        } message: {
            Text(successMessage ?? "")
        }
        .sheet(isPresented: $showingAddPhoneSheet) {
            AddPhoneNumberSheet(userId: user.id) { phoneNumber in
                Task { await loadPhoneNumbers() }
            }
        }

        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .confirmationDialog("Select Image Source", isPresented: $showingImageSource) {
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
    }
    
    // MARK: - Header Section
    
    private var profileHeaderSection: some View {
        HStack(spacing: 16) {
            // Avatar on the left
                        ZStack {
                            if let selectedImage = selectedImage {
                                Image(uiImage: selectedImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                        .frame(width: 80, height: 80)
                                    .clipShape(Circle())
                        .overlay(Circle().stroke(Color.gray.opacity(0.2), lineWidth: 1))
                            } else {
                                AsyncImageView(
                                    url: profileUser.fullAvatarUrl,
                        size: 80,
                        cornerRadius: 40
                                )
                    .overlay(Circle().stroke(Color.gray.opacity(0.2), lineWidth: 1))
                            }
                            
                            if isEditing {
                                Circle()
                        .fill(Color.black.opacity(0.4))
                        .frame(width: 80, height: 80)
                                    .overlay(
                            Group {
                                            if isUploadingAvatar {
                                                ProgressView()
                                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                        .scaleEffect(0.6)
                                            } else {
                                                Image(systemName: "camera.fill")
                                        .font(.title3)
                                                    .foregroundColor(.white)
                                            }
                                        }
                                    )
                                    .onTapGesture {
                                        showingImageSource = true
                                    }
                            }
                        }
                        
            // Details on the right
            VStack(alignment: .leading, spacing: 6) {
                        Text(profileUser.displayName)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                        
                HStack {
                        Text(profileUser.role.displayName)
                            .font(.subheadline)
                        .fontWeight(.medium)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                            .background(
                                Capsule()
                                .fill(roleColor.opacity(0.12))
                            )
                            .foregroundColor(roleColor)
                    
                    Spacer()
                }
                
                if let companyName = profileUser.companyName, !companyName.isEmpty {
                    Text(companyName)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Text(profileUser.email)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Basic Information Section
    
    private var basicInformationSection: some View {
        ProfileSection(title: "Personal Information", icon: "person.fill") {
                        VStack(spacing: 0) {
                ProfileRowView(
                                icon: "person.fill",
                                title: "First Name",
                                value: profileUser.firstName ?? "",
                                isEditing: isEditing,
                    editingValue: $firstName
                            )
                            
                ProfileRowView(
                                icon: "person.fill",
                                title: "Last Name",
                                value: profileUser.lastName ?? "",
                                isEditing: isEditing,
                    editingValue: $lastName
                            )
                            
                            if isEditing {
                    ProfileDateRowView(
                                    icon: "calendar",
                                    title: "Date of Birth",
                                    date: $dateOfBirth
                                )
                } else if let dob = profileUser.dateOfBirth {
                    ProfileRowView(
                                        icon: "calendar",
                                        title: "Date of Birth",
                                        value: formatDate(dob),
                                        isEditing: false
                                    )
                                }
                                
                ProfileTextAreaRowView(
                                        icon: "text.alignleft",
                                        title: "Bio",
                    text: isEditing ? $bio : .constant(profileUser.bio ?? ""),
                    isEditing: isEditing
                )
            }
        }
    }
    
    // MARK: - Contact Information Section
    
    private var contactInformationSection: some View {
        ProfileSection(title: "Contact Information", icon: "phone.fill") {
            VStack(spacing: 0) {
                // Phone Numbers
                ForEach(phoneNumbers) { phoneNumber in
                    PhoneNumberRowView(
                        phoneNumber: phoneNumber,
                        isEditing: isEditing,
                        onDelete: {
                            Task { await deletePhoneNumber(phoneNumber) }
                        },
                        onSetPrimary: {
                            Task { await setPrimaryPhoneNumber(phoneNumber) }
                        }
                    )
                }
                
                        if isEditing {
                    Button(action: { showingAddPhoneSheet = true }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(.blue)
                                .font(.system(size: 16, weight: .medium))
                            Text("Add Phone Number")
                                .foregroundColor(.blue)
                                .font(.system(size: 15, weight: .medium))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(Color.blue.opacity(0.05))
                        .cornerRadius(8)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
        }
    }
    
    // MARK: - Professional Information Section
    
    private var professionalInformationSection: some View {
        ProfileSection(title: "Professional Information", icon: "briefcase.fill") {
            VStack(spacing: 0) {
                ProfileRowView(
                    icon: "building.2.fill",
                    title: "Company",
                    value: profileUser.companyName ?? "",
                    isEditing: isEditing,
                    editingValue: $companyName
                )
                
                ProfileRowView(
                    icon: "tag.fill",
                    title: "Department",
                    value: profileUser.department ?? "",
                    isEditing: isEditing,
                    editingValue: $department
                )
                
                ProfileRowView(
                    icon: "briefcase.fill",
                    title: "Position",
                    value: profileUser.position ?? "",
                    isEditing: isEditing,
                    editingValue: $position
                )
                
                if isEditing {
                    ProfileDateRowView(
                        icon: "calendar.badge.plus",
                        title: "Start Date",
                        date: $startDate
                    )
                } else if let startDate = profileUser.startDate {
                    ProfileRowView(
                        icon: "calendar.badge.plus",
                        title: "Start Date",
                        value: formatDate(startDate),
                        isEditing: false
                    )
                }
            }
        }
    }
    
    // MARK: - Credentials Section
    
    private var credentialsSection: some View {
        EnhancedCredentialsView(
            userId: user.id,
            isReadOnly: false, // User can edit their own credentials
            currentUserId: user.id
        )
    }
    
    // MARK: - Helper Properties
    
    private var roleColor: Color {
        switch profileUser.role {
        case .admin:
            return .red
        case .client:
            return .blue
        case .employee:
            return .green
        }
    }
    
    // MARK: - Actions
    
    private func loadProfileData() async {
        isLoading = true
        defer { isLoading = false }
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await loadProfile() }
            group.addTask { await loadPhoneNumbers() }
        }
    }
    
    private func loadProfile() async {
        do {
            let fetchedUser = try await profileService.fetchUserProfile(userId: user.id)
            await MainActor.run {
                profileUser = fetchedUser
                resetEditingFields()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func loadPhoneNumbers() async {
        do {
            let fetchedPhoneNumbers = try await phoneNumberService.fetchUserPhoneNumbers(userId: user.id)
            await MainActor.run {
                phoneNumbers = fetchedPhoneNumbers
            }
        } catch {
            print("Failed to load phone numbers: \(error)")
        }
    }
    

    
    private func refreshProfile() async {
        await loadProfileData()
    }
    
    private func startEditing() {
        isEditing = true
        resetEditingFields()
    }
    
    private func cancelEditing() {
        isEditing = false
        selectedImage = nil
        resetEditingFields()
    }
    
    private func resetEditingFields() {
        firstName = profileUser.firstName ?? ""
        lastName = profileUser.lastName ?? ""
        bio = profileUser.bio ?? ""
        department = profileUser.department ?? ""
        position = profileUser.position ?? ""
        companyName = profileUser.companyName ?? ""
        dateOfBirth = profileUser.dateOfBirth
        startDate = profileUser.startDate
    }
    
    private func saveProfile() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Upload avatar if changed
            if let selectedImage = selectedImage {
                isUploadingAvatar = true
                defer { isUploadingAvatar = false }
                
                _ = try await profileService.uploadAvatar(userId: user.id, image: selectedImage)
            }
            
            // Update profile
            try await profileService.updateProfile(
                userId: user.id,
                firstName: firstName.isEmpty ? nil : firstName,
                lastName: lastName.isEmpty ? nil : lastName,
                phoneNumber: nil, // Legacy field, now handled by phone numbers table
                dateOfBirth: dateOfBirth,
                bio: bio.isEmpty ? nil : bio,
                department: department.isEmpty ? nil : department,
                position: position.isEmpty ? nil : position,
                companyName: companyName.isEmpty ? nil : companyName,
                startDate: startDate
            )
            
            await MainActor.run {
                isEditing = false
                selectedImage = nil
                successMessage = "Profile updated successfully"
            }
            
            await loadProfile()
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to save profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func deletePhoneNumber(_ phoneNumber: PhoneNumber) async {
        do {
            try await phoneNumberService.deletePhoneNumber(phoneNumberId: phoneNumber.id)
            await loadPhoneNumbers()
        } catch {
            await MainActor.run {
                errorMessage = "Failed to delete phone number: \(error.localizedDescription)"
            }
        }
    }
    
    private func setPrimaryPhoneNumber(_ phoneNumber: PhoneNumber) async {
        do {
            try await phoneNumberService.setPrimaryPhoneNumber(phoneNumberId: phoneNumber.id)
            await loadPhoneNumbers()
        } catch {
            await MainActor.run {
                errorMessage = "Failed to set primary phone number: \(error.localizedDescription)"
            }
        }
    }
    

    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Supporting Views

struct ProfileSection<Content: View>: View {
    let title: String
    let icon: String
    let content: Content
    
    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                    .font(.system(size: 16, weight: .medium))
            
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            .padding(.horizontal, 20)
            
            content
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
                .padding(.horizontal, 16)
        }
        .padding(.bottom, 20)
    }
} 