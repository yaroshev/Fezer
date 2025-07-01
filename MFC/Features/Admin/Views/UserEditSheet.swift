import SwiftUI
import UIKit

struct UserEditSheet: View {
    let user: User
    let currentUser: User
    let onUserUpdated: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManagementService = UserManagementService.shared
    @StateObject private var profileService = ProfileService.shared
    private let phoneNumberService = PhoneNumberService.shared
    
    @State private var profileUser: User
    @State private var isUpdating = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    // Phone Numbers
    @State private var phoneNumbers: [PhoneNumber] = []
    @State private var showingAddPhoneSheet = false
    
    // Editable fields
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var bio = ""
    @State private var department = ""
    @State private var position = ""
    @State private var companyName = ""
    @State private var dateOfBirth: Date?
    @State private var startDate: Date?
    @State private var selectedRole: User.UserRole
    
    // Avatar upload
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingImageSource = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingAvatar = false
    
    init(user: User, currentUser: User, onUserUpdated: @escaping () async -> Void) {
        self.user = user
        self.currentUser = currentUser
        self.onUserUpdated = onUserUpdated
        _profileUser = State(initialValue: user)
        _selectedRole = State(initialValue: user.role)
    }
    
    private var hasChanges: Bool {
        firstName != (profileUser.firstName ?? "") ||
        lastName != (profileUser.lastName ?? "") ||
        bio != (profileUser.bio ?? "") ||
        department != (profileUser.department ?? "") ||
        position != (profileUser.position ?? "") ||
        companyName != (profileUser.companyName ?? "") ||
        dateOfBirth != profileUser.dateOfBirth ||
        startDate != profileUser.startDate ||
        selectedRole != profileUser.role ||
        selectedImage != nil
    }
    
    private var canEditRole: Bool {
        // Admin can edit everyone except themselves
        currentUser.role == .admin && user.id != currentUser.id
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Profile Header Section
                    profileHeaderSection
                    
                    // Personal Information Section
                    personalInformationSection
                    
                    // Contact Information Section
                    contactInformationSection
                    
                    // Professional Information Section
                    professionalInformationSection
                    
                    // Role Management Section (Admin Only)
                    if canEditRole {
                        roleManagementSection
                    }
                    
                    // Credentials Section
                    credentialsSection
                }
                .padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Edit User")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .fontWeight(.medium)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task { await saveChanges() }
                    }
                    .fontWeight(.medium)
                    .disabled(!hasChanges || isUpdating)
                }
            }
            .overlay {
                if isUpdating || isLoading {
                    ProgressView("Updating...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.3))
                }
            }
        }
        .task {
            await loadUserData()
        }
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Success", isPresented: Binding<Bool>(
            get: { successMessage != nil },
            set: { _ in successMessage = nil }
        )) {
            Button("OK") { 
                successMessage = nil
                dismiss()
            }
        } message: {
            Text(successMessage ?? "")
        }
        .sheet(isPresented: $showingAddPhoneSheet) {
            AddPhoneNumberSheet(userId: user.id, onComplete: { phoneNumber in
                Task { await loadPhoneNumbers() }
            })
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
        .onChange(of: selectedImage) { _ in
            if selectedImage != nil {
                Task { await uploadAvatar() }
            }
        }
    }
    
    // MARK: - Profile Header Section
    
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
                
                // Edit overlay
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
            
            // User details on the right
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
    
    // MARK: - Personal Information Section
    
    private var personalInformationSection: some View {
        ProfileSection(title: "Personal Information", icon: "person.fill") {
            VStack(spacing: 0) {
                ProfileRowView(
                    icon: "person.fill",
                    title: "First Name",
                    value: profileUser.firstName ?? "",
                    isEditing: true,
                    editingValue: $firstName
                )
                
                ProfileRowView(
                    icon: "person.fill",
                    title: "Last Name",
                    value: profileUser.lastName ?? "",
                    isEditing: true,
                    editingValue: $lastName
                )
                
                ProfileDateRowView(
                    icon: "calendar",
                    title: "Date of Birth",
                    date: $dateOfBirth
                )
                
                ProfileTextAreaRowView(
                    icon: "text.alignleft",
                    title: "Bio",
                    text: $bio,
                    isEditing: true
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
                        isEditing: true,
                        onDelete: {
                            Task { await deletePhoneNumber(phoneNumber) }
                        },
                        onSetPrimary: {
                            Task { await setPrimaryPhoneNumber(phoneNumber) }
                        }
                    )
                }
                
                // Add Phone Number Button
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
    
    // MARK: - Professional Information Section
    
    private var professionalInformationSection: some View {
        ProfileSection(title: "Professional Information", icon: "briefcase.fill") {
            VStack(spacing: 0) {
                ProfileRowView(
                    icon: "building.2.fill",
                    title: "Company",
                    value: profileUser.companyName ?? "",
                    isEditing: true,
                    editingValue: $companyName
                )
                
                ProfileRowView(
                    icon: "tag.fill",
                    title: "Department",
                    value: profileUser.department ?? "",
                    isEditing: true,
                    editingValue: $department
                )
                
                ProfileRowView(
                    icon: "briefcase.fill",
                    title: "Position",
                    value: profileUser.position ?? "",
                    isEditing: true,
                    editingValue: $position
                )
                
                ProfileDateRowView(
                    icon: "calendar.badge.plus",
                    title: "Start Date",
                    date: $startDate
                )
            }
        }
    }
    
    // MARK: - Role Management Section
    
    private var roleManagementSection: some View {
        ProfileSection(title: "Role Management", icon: "shield.fill") {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "shield.fill")
                        .foregroundColor(.orange)
                        .font(.system(size: 16))
                    
                    Text("User Role")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Picker("Role", selection: $selectedRole) {
                        ForEach(User.UserRole.allCases, id: \.self) { role in
                            Text(role.displayName).tag(role)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                    .accentColor(.blue)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                
                // Role description
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                    
                    Text(roleDescription(for: selectedRole))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
    }
    
    // MARK: - Credentials Section
    
    private var credentialsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "doc.text.fill")
                    .foregroundColor(.blue)
                    .font(.system(size: 18, weight: .medium))
                
                Text("Credentials")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                // View Only badge
                Text("View Only")
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.15))
                    .foregroundColor(.orange)
                    .cornerRadius(4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            EnhancedCredentialsView(
                userId: user.id,
                isReadOnly: true, // Admin viewing mode
                currentUserId: currentUser.id
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
        .padding(.horizontal, 16)
    }
    
    // MARK: - Helper Properties
    
    private var roleColor: Color {
        switch profileUser.role {
        case .admin:
            return .purple
        case .client:
            return .green
        case .employee:
            return .orange
        }
    }
    
    private func roleDescription(for role: User.UserRole) -> String {
        switch role {
        case .admin:
            return "Full access to all features and user management"
        case .employee:
            return "Access to tools, attendance, and work management"
        case .client:
            return "Limited access to view assigned projects and reports"
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
    
    // MARK: - Data Loading
    
    private func loadUserData() async {
        isLoading = true
        defer { isLoading = false }
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await loadUserProfile() }
            group.addTask { await loadPhoneNumbers() }
        }
    }
    
    private func loadUserProfile() async {
        do {
            let fetchedUser = try await profileService.fetchUserProfile(userId: user.id)
            await MainActor.run {
                profileUser = fetchedUser
                resetEditingFields()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load user profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func loadPhoneNumbers() async {
        do {
            let numbers = try await phoneNumberService.fetchUserPhoneNumbers(userId: user.id)
            await MainActor.run {
                phoneNumbers = numbers
            }
        } catch {
            print("Failed to load phone numbers: \(error)")
        }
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
        selectedRole = profileUser.role
    }
    
    // MARK: - Actions
    
    private func saveChanges() async {
        isUpdating = true
        errorMessage = nil
        
        do {
            // Update profile information
            try await profileService.updateProfile(
                userId: user.id,
                firstName: firstName.isEmpty ? nil : firstName,
                lastName: lastName.isEmpty ? nil : lastName,
                phoneNumber: nil, // Phone numbers are handled separately by PhoneNumberService
                dateOfBirth: dateOfBirth,
                bio: bio.isEmpty ? nil : bio,
                department: department.isEmpty ? nil : department,
                position: position.isEmpty ? nil : position,
                companyName: companyName.isEmpty ? nil : companyName,
                startDate: startDate
            )
            
            // Update role if changed and allowed
            if selectedRole != profileUser.role && canEditRole {
                try await userManagementService.updateUserRole(
                    userId: user.id,
                    newRole: selectedRole
                )
            }
            
            await MainActor.run {
                successMessage = "User profile updated successfully!"
                isUpdating = false
            }
            
            await onUserUpdated()
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to update user: \(error.localizedDescription)"
                isUpdating = false
            }
        }
    }
    
    private func uploadAvatar() async {
        guard let image = selectedImage else { return }
        
        isUploadingAvatar = true
        
        do {
            try await profileService.uploadAvatar(userId: user.id, image: image)
            await loadUserProfile() // Reload to get updated avatar URL
        } catch {
            await MainActor.run {
                errorMessage = "Failed to upload avatar: \(error.localizedDescription)"
            }
        }
        
        await MainActor.run {
            isUploadingAvatar = false
            selectedImage = nil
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
}
