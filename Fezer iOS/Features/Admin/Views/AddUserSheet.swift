import SwiftUI
import UIKit

struct AddUserSheet: View {
    let currentUser: User
    let onUserAdded: () async -> Void
    
    init(currentUser: User, onUserAdded: @escaping () async -> Void) {
        self.currentUser = currentUser
        self.onUserAdded = onUserAdded
        
        // Initialize @State properties with default values
        _firstName = State(initialValue: "")
        _lastName = State(initialValue: "")
        _email = State(initialValue: "")
        _selectedRole = State(initialValue: .employee)
        _phoneNumber = State(initialValue: "")
        _dateOfBirth = State(initialValue: nil)
        _bio = State(initialValue: "")
        _department = State(initialValue: "")
        _position = State(initialValue: "")
        _companyName = State(initialValue: "")
        _startDate = State(initialValue: nil)
        _selectedImage = State(initialValue: nil)
        _showingImagePicker = State(initialValue: false)
        _showingImageSource = State(initialValue: false)
        _imagePickerSourceType = State(initialValue: .photoLibrary)
        _isUploadingAvatar = State(initialValue: false)
        _temporaryPassword = State(initialValue: "")
        _showPassword = State(initialValue: false)
        _isCreating = State(initialValue: false)
        _errorMessage = State(initialValue: nil)
        _successMessage = State(initialValue: nil)
        _currentSection = State(initialValue: 0)
    }
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManagementService = UserManagementService.shared
    @StateObject private var profileService = ProfileService.shared
    
    // Basic Information
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var selectedRole: User.UserRole = .employee
    
    // Contact Information
    @State private var phoneNumber = ""
    
    // Personal Information
    @State private var dateOfBirth: Date?
    @State private var bio = ""
    
    // Professional Information
    @State private var department = ""
    @State private var position = ""
    @State private var companyName = ""
    @State private var startDate: Date?
    
    // Profile Picture
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingImageSource = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingAvatar = false
    
    // Credentials (temporary password)
    @State private var temporaryPassword = ""
    @State private var showPassword = false
    
    // State Management
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    @State private var currentSection = 0 // For form navigation
    
    private var isBasicInfoValid: Bool {
        !email.isEmpty && isValidEmail(email) && !firstName.isEmpty && !lastName.isEmpty
    }
    
    private var sections = ["Basic", "Contact", "Personal", "Work", "Photo", "Login"]
    private var sectionIcons = ["person.fill", "phone.fill", "heart.fill", "briefcase.fill", "camera.fill", "key.fill"]
    
    var body: some View {
        NavigationView {
        VStack(spacing: 0) {
                // Section Navigation
                sectionNavigationBar
                
            // Content
                TabView(selection: $currentSection) {
                    basicInfoSection.tag(0)
                    contactInfoSection.tag(1)
                    personalInfoSection.tag(2)
                    professionalInfoSection.tag(3)
                    photoSection.tag(4)
                    credentialsSection.tag(5)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentSection)
                
                // Navigation Buttons
                navigationButtonsSection
                .padding(20)
                .background(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
        }
            .navigationTitle("Create User")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
        .overlay(
            Group {
                if isCreating {
                    processingOverlay
                }
            }
        )
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Success", isPresented: Binding<Bool>(
            get: { successMessage != nil },
            set: { _ in successMessage = nil }
        )) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text(successMessage ?? "")
        }
            .sheet(isPresented: $showingImagePicker) {
                ProfileImagePicker(
                    selectedImage: $selectedImage,
                    sourceType: imagePickerSourceType
                )
            }
            .confirmationDialog("Select Photo Source", isPresented: $showingImageSource, titleVisibility: .visible) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take Photo") {
                        imagePickerSourceType = .camera
                        showingImagePicker = true
                    }
                }
                
                Button("Choose from Library") {
                    imagePickerSourceType = .photoLibrary
                    showingImagePicker = true
                }
                
                Button("Cancel", role: .cancel) { }
            }
        }
        .onAppear {
            generateTemporaryPassword()
        }
    }
    
    // MARK: - Section Navigation Bar
    
    private var sectionNavigationBar: some View {
        VStack(spacing: 12) {
            // Progress Bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 4)
                        .cornerRadius(2)
                    
                    Rectangle()
                        .fill(Color.blue)
                        .frame(width: geometry.size.width * CGFloat(currentSection + 1) / CGFloat(sections.count), height: 4)
                        .cornerRadius(2)
                        .animation(.easeInOut(duration: 0.3), value: currentSection)
                }
            }
            .frame(height: 4)
            
            // Section Indicators
            HStack(spacing: 0) {
                ForEach(0..<sections.count, id: \.self) { index in
                    VStack(spacing: 6) {
                        // Icon Circle
                        ZStack {
                            Circle()
                                .fill(index <= currentSection ? Color.blue : Color.gray.opacity(0.3))
                                .frame(width: 28, height: 28)
                            
                            if index < currentSection {
                                Image(systemName: "checkmark")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            } else if index == currentSection {
                                Image(systemName: sectionIcons[index])
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                            } else {
                                Image(systemName: sectionIcons[index])
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                        
                        // Section Name
                        Text(sections[index])
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundColor(index <= currentSection ? .blue : .gray)
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            currentSection = index
                        }
                    }
                }
            }
            
            // Current Section Title
            Text("\(currentSection + 1) of \(sections.count): \(sections[currentSection])")
                .font(.caption2)
                .foregroundColor(.secondary)
                .animation(.easeInOut(duration: 0.2), value: currentSection)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Basic Info Section
    
    private var basicInfoSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Basic Information")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
            
            VStack(spacing: 16) {
                    FormFieldView(
                        title: "First Name",
                        text: $firstName,
                        placeholder: "Enter first name",
                        isRequired: true
                    )
                    
                    FormFieldView(
                        title: "Last Name",
                        text: $lastName,
                        placeholder: "Enter last name",
                        isRequired: true
                    )
                    
                    FormFieldView(
                        title: "Email Address",
                        text: $email,
                        placeholder: "Enter email address",
                        keyboardType: .emailAddress,
                        isRequired: true
                    )
                    
                    if !email.isEmpty && !isValidEmail(email) {
                        Text("Please enter a valid email address")
                            .font(.caption)
                            .foregroundColor(.red)
                            .padding(.horizontal, 4)
                    }
                    
                    // Role Selection
                VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Role")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                            Text("*")
                                .foregroundColor(.red)
                        }
                        
                        Menu {
                            ForEach(User.UserRole.allCases, id: \.self) { role in
                                Button(role.displayName) {
                                    selectedRole = role
                                }
                            }
                        } label: {
                            HStack {
                                Text(selectedRole.displayName)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                Image(systemName: "chevron.down")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            .padding(12)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                        }
                        
                        Text(roleDescription(for: selectedRole))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Contact Info Section
    
    private var contactInfoSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Contact Information")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
                
                VStack(spacing: 16) {
                    FormFieldView(
                        title: "Phone Number",
                        text: $phoneNumber,
                        placeholder: "Enter phone number",
                        keyboardType: .phonePad
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Personal Info Section
    
    private var personalInfoSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Personal Information")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
                
                VStack(spacing: 16) {
                    // Date of Birth
                VStack(alignment: .leading, spacing: 8) {
                        Text("Date of Birth")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { dateOfBirth ?? Date() },
                                set: { dateOfBirth = $0 }
                            ),
                            displayedComponents: .date
                        )
                        .datePickerStyle(CompactDatePickerStyle())
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                        
                        HStack {
                            Button(dateOfBirth == nil ? "Select Date" : "Clear Date") {
                                dateOfBirth = dateOfBirth == nil ? Date() : nil
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                            
                            Spacer()
                        }
                    }
                    
                    // Bio
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bio")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        TextEditor(text: $bio)
                            .frame(minHeight: 80)
                            .padding(8)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                            .overlay(
                                Group {
                                    if bio.isEmpty {
                                        VStack {
                                            HStack {
                                                Text("Enter bio...")
                                                    .foregroundColor(.secondary)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 16)
                                                
                                                Spacer()
                                            }
                                            
                                            Spacer()
                                        }
                                    }
                                }
                            )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Professional Info Section
    
    private var professionalInfoSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Professional Information")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
                
                VStack(spacing: 16) {
                    FormFieldView(
                        title: "Company Name",
                        text: $companyName,
                        placeholder: "Enter company name"
                    )
                    
                    FormFieldView(
                        title: "Department",
                        text: $department,
                        placeholder: "Enter department"
                    )
                    
                    FormFieldView(
                        title: "Position",
                        text: $position,
                        placeholder: "Enter position/job title"
                    )
                    
                    // Start Date
                VStack(alignment: .leading, spacing: 8) {
                        Text("Start Date")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { startDate ?? Date() },
                                set: { startDate = $0 }
                            ),
                            displayedComponents: .date
                        )
                        .datePickerStyle(CompactDatePickerStyle())
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                        
                        HStack {
                            Button(startDate == nil ? "Select Date" : "Clear Date") {
                                startDate = startDate == nil ? Date() : nil
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                            
                            Spacer()
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Photo Section
    
    private var photoSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Profile Picture")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
                
                VStack(spacing: 20) {
                    // Profile Picture Preview
                    ZStack {
                        Circle()
                            .fill(Color(.systemGray5))
                            .frame(width: 120, height: 120)
                        
                        if let selectedImage = selectedImage {
                            Image(uiImage: selectedImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 120, height: 120)
                                .clipShape(Circle())
                                .overlay(
                                    Circle()
                                        .stroke(Color.blue, lineWidth: 3)
                                )
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.gray)
                                
                                Text("No Photo")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        // Camera button overlay
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Button {
                                    showingImageSource = true
                                } label: {
                                    Image(systemName: "camera.fill")
                                        .font(.title3)
                                        .foregroundColor(.white)
                                        .padding(8)
                                        .background(Color.blue)
                                        .clipShape(Circle())
                                }
                                .disabled(isUploadingAvatar)
                            }
                        }
                        .frame(width: 120, height: 120)
                    }
                    
                    VStack(spacing: 12) {
                        Button {
                            showingImageSource = true
                        } label: {
                            HStack {
                                Image(systemName: "camera.fill")
                                Text(selectedImage == nil ? "Add Profile Picture" : "Change Picture")
                            }
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.blue)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                        }
                        .disabled(isUploadingAvatar)
                        
                        if selectedImage != nil {
                            Button {
                                selectedImage = nil
                            } label: {
                                HStack {
                                    Image(systemName: "trash.fill")
                                    Text("Remove Picture")
                                }
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.red)
                                .padding(12)
                                .frame(maxWidth: .infinity)
                                .background(Color.red.opacity(0.1))
                                .cornerRadius(8)
                            }
                        }
                    }
                    
                    Text("The user can update their profile picture later from their profile settings.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Credentials Section
    
    private var credentialsSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Login Credentials")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top)
                
                VStack(spacing: 16) {
                    // Email (readonly)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Login Email")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                        Text(email.isEmpty ? "Enter email in Basic Info section" : email)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                            .foregroundColor(email.isEmpty ? .secondary : .primary)
                    }
                    
                    // Temporary Password
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Temporary Password")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        HStack {
                            if showPassword {
                                Text(temporaryPassword)
                                    .textSelection(.enabled)
                            } else {
                                Text(String(repeating: "•", count: temporaryPassword.count))
                            }
                            
                            Spacer()
                            
                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                    .foregroundColor(.blue)
                            }
                            
                            Button {
                                generateTemporaryPassword()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(.blue)
                            }
            }
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
                        Button {
                            UIPasteboard.general.string = temporaryPassword
                        } label: {
                            HStack {
                                Image(systemName: "doc.on.doc.fill")
                                Text("Copy Password")
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                    
                                        // Instructions
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                            
                            Text("Automatic Email Setup")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• User will receive welcome email with secure login credentials")
                            Text("• Email includes account confirmation link")
                            Text("• They must confirm email before first login")
                            Text("• Password above is for admin reference only")
                            Text("• System generates secure password for actual account")
                        }
                .font(.caption)
                .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color.green.opacity(0.05))
                    .cornerRadius(8)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    // MARK: - Navigation Buttons
    
    private var navigationButtonsSection: some View {
        HStack(spacing: 12) {
            // Previous Button
            if currentSection > 0 {
            Button {
                    withAnimation {
                        currentSection -= 1
                    }
            } label: {
                HStack {
                        Image(systemName: "chevron.left")
                        Text("Previous")
                    }
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
                .disabled(isCreating)
            }
            
            // Next/Create Button
            Button {
                if currentSection < sections.count - 1 {
                    withAnimation {
                        currentSection += 1
                    }
                } else {
                Task {
                    await createUser()
                    }
                }
            } label: {
                HStack {
                    if currentSection < sections.count - 1 {
                        Text("Next")
                        Image(systemName: "chevron.right")
                    } else {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Create User")
                    }
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(
                    currentSection == sections.count - 1 
                        ? (isBasicInfoValid ? Color.blue : Color.gray)
                        : Color.blue
                )
                .cornerRadius(8)
            }
            .disabled(
                isCreating || 
                (currentSection == sections.count - 1 && !isBasicInfoValid)
            )
        }
    }
    
    // MARK: - Processing Overlay
    
    private var processingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)
                
                Text("Creating user account...")
                    .font(.headline)
                    .foregroundColor(.white)
                
                if isUploadingAvatar {
                    Text("Uploading profile picture...")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                }
            }
            .padding(32)
            .background(Color.black.opacity(0.8))
            .cornerRadius(16)
        }
    }
    
    // MARK: - Helper Functions
    
    private func roleDescription(for role: User.UserRole) -> String {
        switch role {
        case .admin:
            return "Full access to all features and user management"
        case .developer:
            return "Developer access: feature flags, diagnostics, internal tools"
        case .employee:
            return "Access to tools, attendance, and work management"
        case .client:
            return "Limited access to view assigned projects and reports"
        }
    }
    
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegEx = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPred = NSPredicate(format:"SELF MATCHES %@", emailRegEx)
        return emailPred.evaluate(with: email)
    }
    
    private func generateTemporaryPassword() {
        let characters = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*"
        temporaryPassword = String((0..<12).map{ _ in characters.randomElement()! })
    }
    
    private func createUser() async {
        isCreating = true
        errorMessage = nil
        
        do {
            // Step 1: Create the user account
            let newUser = try await userManagementService.createUser(
                email: email,
                firstName: firstName,
                lastName: lastName,
                role: selectedRole
            )
            
            // Step 2: Update complete profile information
            try await profileService.updateProfile(
                userId: newUser.id,
                firstName: firstName.isEmpty ? nil : firstName,
                lastName: lastName.isEmpty ? nil : lastName,
                phoneNumber: phoneNumber.isEmpty ? nil : phoneNumber,
                dateOfBirth: dateOfBirth,
                bio: bio.isEmpty ? nil : bio,
                department: department.isEmpty ? nil : department,
                position: position.isEmpty ? nil : position,
                companyName: companyName.isEmpty ? nil : companyName,
                startDate: startDate
            )
            
            // Step 3: Upload profile picture if provided
            if let selectedImage = selectedImage {
                isUploadingAvatar = true
                defer { isUploadingAvatar = false }
                
                _ = try await profileService.uploadAvatar(userId: newUser.id, image: selectedImage)
            }
            
            await MainActor.run {
                successMessage = """
                ✅ User \(newUser.displayName) created successfully!
                
                📧 Welcome email sent to: \(email)
                🔑 The user will receive their login credentials via email
                
                ⚠️ They must confirm their email address before first login
                """
                isCreating = false
            }
            
            await onUserAdded()
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to create user: \(error.localizedDescription)"
                isCreating = false
            }
        }
    }
}

// MARK: - Form Field View

struct FormFieldView: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var keyboardType: UIKeyboardType = .default
    var isRequired: Bool = false
    
    init(
        title: String,
        text: Binding<String>,
        placeholder: String,
        keyboardType: UIKeyboardType = .default,
        isRequired: Bool = false
    ) {
        self.title = title
        self._text = text
        self.placeholder = placeholder
        self.keyboardType = keyboardType
        self.isRequired = isRequired
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                if isRequired {
                    Text("*")
                        .foregroundColor(.red)
                }
            }
            
            TextField(placeholder, text: $text)
                .keyboardType(keyboardType)
                .autocapitalization(keyboardType == .emailAddress ? .none : .sentences)
                .autocorrectionDisabled(keyboardType == .emailAddress)
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(.systemGray4), lineWidth: 1)
            )
        }
    }
}

#Preview {
    AddUserSheet(
        currentUser: User(
            id: UUID(),
            email: "admin@example.com",
            firstName: "Admin",
            lastName: "User",
            role: .admin
        ),
        onUserAdded: { }
    )
} 
