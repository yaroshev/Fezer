import SwiftUI
import UIKit
import PDFKit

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
    @State private var isRefreshing = false // Track refresh state separately
    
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
    
    // Credentials Add Sheet & Refresh
    @State private var showingAddCredentialSheet = false
    @State private var credentialsRefreshID = UUID()
    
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
        // Credential add sheet
        .sheet(isPresented: $showingAddCredentialSheet) {
            AddCredentialSheet(userId: user.id) { _ in
                // Refresh list by changing id
                credentialsRefreshID = UUID()
            }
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
        VStack(alignment: .leading, spacing: 12) {
            // Section Header (mirrors other sections but without extra card background)
            HStack(spacing: 8) {
                Image(systemName: "doc.text.fill")
                    .foregroundColor(.blue)
                    .font(.system(size: 16, weight: .medium))
                Text("Credentials")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                Spacer()
                // Plus-circle button
                Button(action: {
                    showingAddCredentialSheet = true
                }) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(6)
                        .background(Circle().fill(Color.blue))
                }
            }
            .padding(.horizontal, 20)

            // Horizontal list of credential cards
            CredentialsListView(userId: user.id, isReadOnly: false, showAddCard: false)
                .id(credentialsRefreshID) // force reload after add
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 20)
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
        // Prevent overlapping operations
        guard !isLoading else { return }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    await loadProfile()
                }
                group.addTask {
                    await loadPhoneNumbers()
                }
            }
        } catch {
            // Handle cancellation gracefully
            if error is CancellationError {
                print("ProfileView: Profile data loading was cancelled")
                return
            }
            await MainActor.run {
                errorMessage = "Failed to load profile data"
            }
        }
    }
    
    private func loadProfile() async {
        do {
            let fetchedUser = try await profileService.fetchUserProfile(userId: user.id)
            
            // Check if task was cancelled before updating UI
            guard !Task.isCancelled else { return }
            
            await MainActor.run {
                profileUser = fetchedUser
                resetEditingFields()
            }
        } catch {
            // Handle cancellation gracefully
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                print("ProfileView: Profile loading was cancelled")
                return
            }
            
            await MainActor.run {
                errorMessage = "Failed to load profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func loadPhoneNumbers() async {
        do {
            let fetchedPhoneNumbers = try await phoneNumberService.fetchUserPhoneNumbers(userId: user.id)
            
            // Check if task was cancelled before updating UI
            guard !Task.isCancelled else { return }
            
            await MainActor.run {
                phoneNumbers = fetchedPhoneNumbers
            }
        } catch {
            // Handle cancellation gracefully - don't show error for phone numbers
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                print("ProfileView: Phone numbers loading was cancelled")
                return
            }
            
            print("Failed to load phone numbers: \(error)")
        }
    }
    
    private func refreshProfile() async {
        // Prevent overlapping refresh operations
        guard !isLoading, !isRefreshing else { return }
        
        isRefreshing = true
        defer { isRefreshing = false }
        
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

// MARK: - Credentials List View

struct CredentialsListView: View {
    let userId: UUID
    let isReadOnly: Bool
    let showAddCard: Bool
    @State private var credentials: [Credential] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingAddCredential = false
    @State private var selectedCredential: Credential?
    @State private var showingCredentialDetail = false
    @StateObject private var credentialsService = CredentialsService.shared
    
    init(userId: UUID, isReadOnly: Bool = false, showAddCard: Bool = true) {
        self.userId = userId
        self.isReadOnly = isReadOnly
        self.showAddCard = showAddCard
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .frame(height: 140)
            } else if credentials.isEmpty {
                // Empty state
                VStack(spacing: 8) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 28))
                        .foregroundColor(.gray.opacity(0.6))
                    Text(isReadOnly ? "No documents available" : "Add your first document")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if !isReadOnly {
                        Button(action: { showingAddCredential = true }) {
                            Text("Add Document")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 140)
            } else {
                // Horizontal scroll of documents
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 16) {
                        ForEach(credentials) { credential in
                            DocumentCardView(
                                credential: credential,
                                onTap: {
                                    selectedCredential = credential
                                    showingCredentialDetail = true
                                },
                                onDelete: isReadOnly ? nil : {
                                    Task { await deleteCredential(credential) }
                                }
                            )
                        }
                        
                        if !isReadOnly && showAddCard {
                            AddDocumentButton(action: { showingAddCredential = true })
                        }
                    }
                    .padding(.horizontal)
                }
                .frame(height: 140)
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { gesture in
                            // Only allow horizontal scrolling
                            guard abs(gesture.translation.width) > abs(gesture.translation.height) else {
                                return
                            }
                        }
                )
            }
        }
        .sheet(isPresented: $showingAddCredential) {
            AddCredentialSheet(userId: userId) { newCredential in
                credentials.append(newCredential)
            }
        }
        .sheet(isPresented: $showingCredentialDetail) {
            if let credential = selectedCredential {
                DocumentPreviewSheet(credential: credential, isReadOnly: isReadOnly)
            }
        }
        .onAppear { Task { await loadCredentials() } }
        .refreshable { await loadCredentials() }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.credentialDeleted)) { _ in
            Task { await loadCredentials() }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func loadCredentials() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await credentialsService.fetchUserCredentials(userId: userId)
            await MainActor.run {
                credentials = fetched
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load documents: \(error.localizedDescription)"
            }
        }
    }
    
    private func deleteCredential(_ credential: Credential) async {
        guard !isReadOnly else { return }
        do {
            try await credentialsService.deleteCredential(credentialId: credential.id)
            await loadCredentials()
        } catch {
            await MainActor.run {
                errorMessage = "Failed to delete document: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Document Card View
struct DocumentCardView: View {
    let credential: Credential
    let onTap: () -> Void
    let onDelete: (() -> Void)?
    
    @State private var previewImage: UIImage?
    @State private var isLoadingPreview = false
    @StateObject private var credentialsService = CredentialsService.shared
    
    private var isPDF: Bool {
        credential.fileType.lowercased() == "pdf"
    }
    
    private var isImage: Bool {
        ["jpg", "jpeg", "png", "gif", "tiff", "bmp"].contains(credential.fileType.lowercased())
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                // Preview area
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.systemGray6))
                        .frame(height: 90)
                    
                    if let previewImage = previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else if isLoadingPreview {
                        ProgressView()
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: credential.fileTypeIcon)
                            .font(.system(size: 24))
                            .foregroundColor(.blue)
                    }
                    
                    // Status indicator (if applicable)
                    if let _ = credential.expiryDate {
                        VStack {
                            HStack {
                                Spacer()
                                Circle()
                                    .fill(Color(credential.statusColor))
                                    .frame(width: 8, height: 8)
                                    .padding(4)
                            }
                            Spacer()
                        }
                    }
                }
                
                // Title
                Text(credential.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                if let org = credential.issuingOrganization {
                    Text(org)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(width: 140)
        }
        .contextMenu {
            Button(action: onTap) {
                Label("View", systemImage: "eye")
            }
            
            if let onDelete = onDelete {
                Button(role: .destructive, action: onDelete) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .onAppear {
            if (isImage || isPDF) && previewImage == nil {
                loadPreview()
            }
        }
    }
    
    private func loadPreview() {
        isLoadingPreview = true
        Task {
            do {
                let data = try await credentialsService.downloadCredentialFile(filePath: credential.filePath)
                await MainActor.run {
                    if isPDF {
                        previewImage = generatePDFThumbnail(from: data)
                    } else {
                        previewImage = UIImage(data: data)
                    }
                    isLoadingPreview = false
                }
            } catch {
                await MainActor.run {
                    isLoadingPreview = false
                }
            }
        }
    }
    
    private func generatePDFThumbnail(from data: Data) -> UIImage? {
        guard let pdfDoc = PDFDocument(data: data),
              let pdfPage = pdfDoc.page(at: 0) else {
            return nil
        }
        
        let pageRect = pdfPage.bounds(for: .mediaBox)
        let renderer = UIGraphicsImageRenderer(size: pageRect.size)
        
        let thumbnail = renderer.image { context in
            UIColor.white.setFill()
            context.fill(pageRect)
            
            context.cgContext.translateBy(x: 0, y: pageRect.size.height)
            context.cgContext.scaleBy(x: 1.0, y: -1.0)
            
            pdfPage.draw(with: .mediaBox, to: context.cgContext)
        }
        
        return thumbnail
    }
}

// MARK: - Add Document Button
struct AddDocumentButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(alignment: .center, spacing: 8) {
                // Preview-style rectangle to match DocumentCardView
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.systemGray6))
                        .frame(height: 90)

                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(.blue)
                }

                Text("Add")
                    .font(.subheadline)
                    .foregroundColor(.blue)
            }
            .frame(width: 140) // Match DocumentCardView width for perfect alignment
        }
    }
}

// MARK: - Document Preview Sheet
struct DocumentPreviewSheet: View {
    let credential: Credential
    @Environment(\.dismiss) private var dismiss
    @State private var fileData: Data?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showShareSheet = false
    @State private var showDeleteConfirm = false
    @StateObject private var credentialsService = CredentialsService.shared
    let isReadOnly: Bool
    
    private var isPDF: Bool {
        credential.fileType.lowercased() == "pdf"
    }
    
    private var isImage: Bool {
        ["jpg", "jpeg", "png", "gif", "tiff", "bmp"].contains(credential.fileType.lowercased())
    }
    
    var body: some View {
        NavigationView {
            List {
                // Preview Section
                Section {
                    if isLoading {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .listRowBackground(Color(.systemGroupedBackground))
                    } else if let fileData = fileData {
                        Group {
                            if isImage, let image = UIImage(data: fileData) {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: 300)
                            } else if isPDF, let pdfDoc = PDFDocument(data: fileData) {
                                TabView {
                                    ForEach(0..<pdfDoc.pageCount, id: \.self) { index in
                                        if let page = pdfDoc.page(at: index) {
                                            Image(uiImage: renderPDFPage(page))
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                        }
                                    }
                                }
                                .frame(height: 300)
                                .tabViewStyle(.page)
                                .indexViewStyle(.page(backgroundDisplayMode: .always))
                            } else {
                                HStack {
                                    Spacer()
                                    VStack(spacing: 12) {
                                        Image(systemName: credential.fileTypeIcon)
                                            .font(.system(size: 40))
                                            .foregroundColor(.blue)
                                        Text(credential.fileName)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .frame(height: 200)
                            }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color(.systemGroupedBackground))
                    }
                }
                
                // Document Info Section
                Section("Document Information") {
                    HStack {
                        Text("Type")
                        Spacer()
                        Text(credential.fileType.uppercased())
                    }
                    
                    HStack {
                        Text("Size")
                        Spacer()
                        Text(credential.formattedFileSize)
                    }
                    
                    if let issueDate = credential.issueDate {
                        HStack {
                            Text("Issued")
                            Spacer()
                            Text(formatDate(issueDate))
                        }
                    }
                    
                    if let expiryDate = credential.expiryDate {
                        HStack {
                            Text("Expires")
                            Spacer()
                            Text(formatDate(expiryDate))
                            Text(credential.statusText)
                                .font(.caption)
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color(credential.statusColor))
                                .cornerRadius(4)
                        }
                    }
                    
                    if let org = credential.issuingOrganization {
                        HStack {
                            Text("Issuing Organization")
                            Spacer()
                            Text(org)
                        }
                    }
                }
                
                // Description Section
                if let description = credential.description, !description.isEmpty {
                    Section("Description") {
                        Text(description)
                            .font(.body)
                    }
                }
                
                // Actions Section
                Section {
                    Button(action: {
                        showShareSheet = true
                    }) {
                        Label("Share Document", systemImage: "square.and.arrow.up")
                    }
                    .disabled(fileData == nil)
                    
                    if !isReadOnly {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete Document", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(credential.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Error", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("Delete Document", isPresented: $showDeleteConfirm) {
                Button("Delete", role: .destructive) {
                    Task { await deleteDocument() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Are you sure you want to delete this document? This action cannot be undone.")
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = tempShareURL {
                    ActivityView(activityItems: [url], applicationActivities: nil)
                        .presentationDetents([.medium, .large])
                }
            }
        }
        .task {
            await loadFileData()
        }
    }
    
    private func loadFileData() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let data = try await credentialsService.downloadCredentialFile(filePath: credential.filePath)
            await MainActor.run {
                fileData = data
            }
            // Prepare share URL after data is available
            prepareShareURL()
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load file: \(error.localizedDescription)"
            }
        }
    }
    
    private func renderPDFPage(_ page: PDFPage) -> UIImage {
        let pageRect = page.bounds(for: .mediaBox)
        let renderer = UIGraphicsImageRenderer(size: pageRect.size)
        
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(pageRect)
            
            context.cgContext.translateBy(x: 0, y: pageRect.size.height)
            context.cgContext.scaleBy(x: 1.0, y: -1.0)
            
            page.draw(with: .mediaBox, to: context.cgContext)
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
    
    // MARK: - Private Helpers
    @State private var tempShareURL: URL?

    private func prepareShareURL() {
        guard let fileData = fileData else { return }
        let tempDir = FileManager.default.temporaryDirectory
        let url = tempDir.appendingPathComponent(credential.fileName)
        do {
            try fileData.write(to: url, options: .atomic)
            tempShareURL = url
        } catch {
            self.errorMessage = "Failed to prepare file for sharing: \(error.localizedDescription)"
        }
    }

    private func deleteDocument() async {
        do {
            try await credentialsService.deleteCredential(credentialId: credential.id)
            NotificationCenter.default.post(name: NotificationNames.credentialDeleted, object: nil)
            await MainActor.run {
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to delete document: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Activity View (Share Sheet Wrapper)
struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    let applicationActivities: [UIActivity]?

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}


