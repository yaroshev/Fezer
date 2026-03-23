import SwiftUI
import UIKit
import PDFKit

struct ProfileView: View {
    let user: User
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var profileService = ProfileService.shared
    @StateObject private var phoneNumberService = PhoneNumberService.shared
    @ObservedObject private var authManager = AuthManager.shared
    
    @State private var profileUser: User
    
    /// Only the profile owner can edit. Others see read-only. When own profile, all fields are always editable.
    private var isOwnProfile: Bool {
        authManager.currentUser?.id == user.id
    }
    
    @State private var isLoading = false
    @State private var hasUnsavedChanges = false
    @State private var errorMessage: String?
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
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    profileHeaderSection
                    basicInformationSection
                    contactInformationSection
                    professionalInformationSection
                    credentialsSection
                }
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ProfileDesign.pageBackground(colorScheme: colorScheme))
            .refreshable {
                await refreshProfile()
            }
            .navigationTitle(isOwnProfile ? "Profile" : profileUser.displayName)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isOwnProfile {
                        HStack(spacing: 12) {
                            if hasUnsavedChanges {
                                Button("Save") {
                                    Task { await saveProfile() }
                                }
                                .fontWeight(.semibold)
                                .disabled(isLoading)
                            }
                            NavigationLink(destination: SettingsView(user: profileUser)) {
                                Image(systemName: "gearshape")
                            }
                        }
                    }
                }
            }
            .overlay {
                if isLoading && !isRefreshing {
                    Color.black.opacity(0.15)
                        .ignoresSafeArea()
                    ProgressView()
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
        .sheet(isPresented: $showingAddPhoneSheet) {
            AddPhoneNumberSheet(userId: user.id) { phoneNumber in
                Task { await loadPhoneNumbers() }
            }
        }

        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .onChange(of: selectedImage) { _, new in
            if new != nil { hasUnsavedChanges = true }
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
    
    @ViewBuilder
    private var profileAvatarView: some View {
        let size: CGFloat = 72
        Group {
            if let selectedImage = selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                AsyncImageView(url: profileUser.fullAvatarUrl, size: size, cornerRadius: size / 2)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if isOwnProfile {
                Button { showingImageSource = true } label: {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(Circle().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: 4)
            }
        }
        .overlay {
            if isOwnProfile && isUploadingAvatar {
                Circle()
                    .fill(.black.opacity(0.4))
                    .overlay(ProgressView().tint(.white).controlSize(.small))
            }
        }
    }
    
    private var profileHeaderSection: some View {
        HStack(spacing: 20) {
            profileAvatarView
            
            VStack(alignment: .leading, spacing: 6) {
                Text(profileUser.displayName)
                    .font(.title2)
                    .fontWeight(.semibold)
                Text(profileUser.role.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(roleColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(roleColor.opacity(0.15)))
                if let companyName = profileUser.companyName, !companyName.isEmpty {
                    Text(companyName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(profileUser.email)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            Spacer(minLength: 0)
        }
        .padding(20)
        .profileCardStyle()
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
    
    // MARK: - Basic Information Section
    
    private var basicInformationSection: some View {
        ProfileSection(title: "Personal Information", icon: "person.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "person.fill", title: "First Name", value: profileUser.firstName ?? "", isEditing: isOwnProfile, editingValue: $firstName)
                    .onChange(of: firstName) { _, _ in markUnsaved() }
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "person.fill", title: "Last Name", value: profileUser.lastName ?? "", isEditing: isOwnProfile, editingValue: $lastName)
                    .onChange(of: lastName) { _, _ in markUnsaved() }
                Divider().padding(.leading, 54)
                if isOwnProfile {
                    ProfileDateRowView(icon: "calendar", title: "Date of Birth", date: $dateOfBirth)
                        .onChange(of: dateOfBirth) { _, _ in markUnsaved() }
                    Divider().padding(.leading, 54)
                } else if let dob = profileUser.dateOfBirth {
                    ProfileRowView(icon: "calendar", title: "Date of Birth", value: formatDate(dob), isEditing: false)
                    Divider().padding(.leading, 54)
                }
                ProfileTextAreaRowView(icon: "text.alignleft", title: "Bio", text: $bio, isEditing: isOwnProfile)
                    .onChange(of: bio) { _, _ in markUnsaved() }
            }
        }
    }
    
    // MARK: - Contact Information Section
    
    private var contactInformationSection: some View {
        ProfileSection(title: "Contact Information", icon: "phone.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "envelope.fill", title: "Email", value: profileUser.email, isEditing: false)
                Divider().padding(.leading, 54)
                ForEach(phoneNumbers) { phoneNumber in
                    PhoneNumberRowView(
                        phoneNumber: phoneNumber,
                        isEditing: isOwnProfile,
                        onDelete: { Task { await deletePhoneNumber(phoneNumber) } },
                        onSetPrimary: { Task { await setPrimaryPhoneNumber(phoneNumber) } }
                    )
                    Divider().padding(.leading, 54)
                }
                if isOwnProfile {
                    Button(action: { showingAddPhoneSheet = true }) {
                        HStack(spacing: 14) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 22, alignment: .center)
                            Text("Add Phone Number")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundStyle(.blue)
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    // MARK: - Professional Information Section
    
    private var professionalInformationSection: some View {
        ProfileSection(title: "Professional Information", icon: "briefcase.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "building.2.fill", title: "Company", value: profileUser.companyName ?? "", isEditing: isOwnProfile, editingValue: $companyName)
                    .onChange(of: companyName) { _, _ in markUnsaved() }
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "tag.fill", title: "Department", value: profileUser.department ?? "", isEditing: isOwnProfile, editingValue: $department)
                    .onChange(of: department) { _, _ in markUnsaved() }
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "briefcase.fill", title: "Position", value: profileUser.position ?? "", isEditing: isOwnProfile, editingValue: $position)
                    .onChange(of: position) { _, _ in markUnsaved() }
                Divider().padding(.leading, 54)
                if isOwnProfile {
                    ProfileDateRowView(icon: "calendar.badge.plus", title: "Start Date", date: $startDate)
                        .onChange(of: startDate) { _, _ in markUnsaved() }
                } else if let startDate = profileUser.startDate {
                    ProfileRowView(icon: "calendar.badge.plus", title: "Start Date", value: formatDate(startDate), isEditing: false)
                }
            }
        }
    }
    
    // MARK: - Credentials Section
    
    private var credentialsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Credentials")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Spacer()
                if isOwnProfile {
                    Button(action: { showingAddCredentialSheet = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.blue)
                    }
                }
            }
            .padding(.horizontal, 4)

            CredentialsListView(userId: user.id, isReadOnly: !isOwnProfile, showAddCard: false)
                .id(credentialsRefreshID)
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Helper Properties
    
    private var roleColor: Color {
        switch profileUser.role {
        case .developer:
            return .indigo
        case .user:
            return .blue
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
        guard !isLoading, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await loadProfileData()
    }
    
    private func markUnsaved() {
        guard isOwnProfile else { return }
        hasUnsavedChanges = true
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
        hasUnsavedChanges = false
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
                selectedImage = nil
            }
            
            await loadProfile()
            
            if isOwnProfile {
                await MainActor.run {
                    authManager.updateCurrentUser(profileUser)
                    hasUnsavedChanges = false
                }
            }
            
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
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            
            content
                .profileCardStyle()
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Horizontal Scroll View (direction-locked to prevent vertical drag on parent)

struct HorizontalScrollView<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        HorizontalScrollViewRepresentable(content: content)
    }
}

private struct HorizontalScrollViewRepresentable<Content: View>: UIViewControllerRepresentable {
    let content: Content
    
    func makeUIViewController(context: Context) -> HorizontalScrollHostController<Content> {
        HorizontalScrollHostController(content: content)
    }
    
    func updateUIViewController(_ uiViewController: HorizontalScrollHostController<Content>, context: Context) {}
}

private class HorizontalScrollHostController<Content: View>: UIViewController {
    let content: Content
    
    init(content: Content) {
        self.content = content
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.alwaysBounceVertical = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        
        let hosting = UIHostingController(rootView: content)
        addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(hosting.view)
        
        NSLayoutConstraint.activate([
            scrollView.contentLayoutGuide.leadingAnchor.constraint(equalTo: hosting.view.leadingAnchor),
            scrollView.contentLayoutGuide.trailingAnchor.constraint(equalTo: hosting.view.trailingAnchor),
            scrollView.contentLayoutGuide.topAnchor.constraint(equalTo: hosting.view.topAnchor),
            scrollView.contentLayoutGuide.bottomAnchor.constraint(equalTo: hosting.view.bottomAnchor),
            scrollView.frameLayoutGuide.heightAnchor.constraint(equalTo: hosting.view.heightAnchor)
        ])
        
        hosting.didMove(toParent: self)
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            view.topAnchor.constraint(equalTo: scrollView.topAnchor),
            view.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor)
        ])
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
                // Horizontal scroll of documents (direction-locked to prevent vertical drag on parent)
                HorizontalScrollView {
                    LazyHStack(spacing: 16) {
                        ForEach(credentials) { credential in
                            DocumentCardView(
                                credential: credential,
                                onTap: {
                                    selectedCredential = credential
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
            }
        }
        .sheet(isPresented: $showingAddCredential) {
            AddCredentialSheet(userId: userId) { newCredential in
                credentials.append(newCredential)
            }
        }
        .sheet(item: $selectedCredential) { credential in
            DocumentPreviewSheet(credential: credential, isReadOnly: isReadOnly)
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
    
    @Environment(\.colorScheme) private var colorScheme
    @State private var previewImage: UIImage?
    @State private var isLoadingPreview = false
    @StateObject private var credentialsService = CredentialsService.shared
    
    private var isPDF: Bool {
        credential.fileType.lowercased() == "pdf"
    }
    
    private var isImage: Bool {
        ["jpg", "jpeg", "png", "gif", "tiff", "bmp"].contains(credential.fileType.lowercased())
    }
    
    private var previewBackground: Color {
        colorScheme == .dark ? Color(.tertiarySystemGroupedBackground) : Color(.systemGray6)
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(previewBackground)
                        .frame(height: 90)
                    
                    if let previewImage = previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else if isLoadingPreview {
                        ProgressView()
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: credential.fileTypeIcon)
                            .font(.system(size: 24))
                            .foregroundStyle(.blue)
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
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                
                if let org = credential.issuingOrganization {
                    Text(org)
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
                        .frame(minHeight: 200)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color(.systemGroupedBackground))
                    } else if let fileData = fileData {
                        Group {
                            if isImage, let image = UIImage(data: fileData) {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: 300)
                            } else if isPDF {
                                StandardizedPDFPreview(data: fileData, fileName: credential.fileName)
                                    .frame(height: 300)
                                    .clipped()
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
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 40))
                                .foregroundStyle(.secondary)
                            Text(errorMessage ?? "Unable to load document")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 120)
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


