import SwiftUI

struct UserEditSheet: View {
    let user: User
    let currentUser: User
    let onUserUpdated: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var firstName: String
    @State private var lastName: String
    @State private var selectedRole: User.UserRole
    @State private var isUpdating = false
    @State private var isLoadingDetails = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    init(user: User, currentUser: User, onUserUpdated: @escaping () async -> Void) {
        self.user = user
        self.currentUser = currentUser
        self.onUserUpdated = onUserUpdated
        
        // Initialize state with current user values
        _firstName = State(initialValue: user.firstName ?? "")
        _lastName = State(initialValue: user.lastName ?? "")
        _selectedRole = State(initialValue: user.role)
    }
    
    private var hasChanges: Bool {
        firstName != (user.firstName ?? "") ||
        lastName != (user.lastName ?? "") ||
        selectedRole != user.role
    }
    
    private var canEditRole: Bool {
        // Admin can edit everyone except themselves
        currentUser.role == .admin && user.id != currentUser.id
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // User Info Section
                userInfoSection
                
                // Profile Edit Section
                profileEditSection
                
                // Role Management Section
                if canEditRole {
                    roleManagementSection
                }
                
                // Actions Section
                actionsSection
            }
            .padding(20)
        }
        .navigationTitle("Edit User")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    Task {
                        await saveChanges()
                    }
                }
                .fontWeight(.semibold)
                .disabled(!hasChanges || isUpdating)
            }
        }
        .overlay(
            Group {
                if isUpdating {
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
        .onAppear {
            // Initialize the form fields with user data
            firstName = user.firstName ?? ""
            lastName = user.lastName ?? ""
            selectedRole = user.role
        }
    }
    
    // MARK: - User Info Section
    
    private var userInfoSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("User Information")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 12) {
                HStack {
                    Circle()
                        .fill(roleColor(for: user.role))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Text(initials)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                        )
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.displayName)
                            .font(.title3)
                            .fontWeight(.semibold)
                        
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        UserRoleBadge(role: user.role)
                    }
                    
                    Spacer()
                }
                
                if user.id == currentUser.id {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        
                        Text("This is your account")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Profile Edit Section
    
    private var profileEditSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Profile Details")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("First Name")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    TextField("Enter first name", text: $firstName)
                        .textFieldStyle(ModernTextFieldStyle())
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Last Name")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    TextField("Enter last name", text: $lastName)
                        .textFieldStyle(ModernTextFieldStyle())
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Email")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text(user.email)
                        .font(.body)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                        .overlay(
                            Text("Email cannot be changed")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.trailing, 12),
                            alignment: .trailing
                        )
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Role Management Section
    
    private var roleManagementSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Role Management")
                .font(.headline)
                .fontWeight(.semibold)
            
            HStack {
                Text("Role")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Picker("Select Role", selection: $selectedRole) {
                    ForEach(User.UserRole.allCases, id: \.self) { role in
                        Text(role.displayName)
                            .tag(role)
                    }
                }
                .pickerStyle(MenuPickerStyle())
                .accentColor(.blue)
                .disabled(!canEditRole)
            }
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
            if !canEditRole {
                Text("Role cannot be modified for your own account")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            } else {
                // Role description
                Text(roleDescription(for: selectedRole))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Role Description Helper
    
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
    
    // MARK: - Actions Section
    
    private var actionsSection: some View {
        VStack(spacing: 12) {
            if hasChanges {
                Text("You have unsaved changes")
                    .font(.caption)
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            Button {
                Task {
                    await saveChanges()
                }
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                    
                    Text("Save Changes")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(hasChanges ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(!hasChanges || isUpdating)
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
                
                Text("Updating user...")
                    .font(.headline)
                    .foregroundColor(.white)
            }
            .padding(32)
            .background(Color.black.opacity(0.8))
            .cornerRadius(16)
        }
    }
    
    // MARK: - Computed Properties
    
    private var initials: String {
        let first = firstName.isEmpty ? user.firstName?.first : firstName.first
        let last = lastName.isEmpty ? user.lastName?.first : lastName.first
        return "\(first?.uppercased() ?? "")\(last?.uppercased() ?? "")"
    }
    
    private func roleColor(for role: User.UserRole) -> Color {
        switch role {
        case .admin:
            return .purple
        case .employee:
            return .orange
        case .client:
            return .green
        }
    }
    
    // MARK: - Actions
    
    private func saveChanges() async {
        isUpdating = true
        errorMessage = nil
        
        do {
            // Update profile if name changed
            if firstName != (user.firstName ?? "") || lastName != (user.lastName ?? "") {
                try await userManagementService.updateUserProfile(
                    userId: user.id,
                    firstName: firstName.isEmpty ? nil : firstName,
                    lastName: lastName.isEmpty ? nil : lastName
                )
            }
            
            // Update role if changed and allowed
            if selectedRole != user.role && canEditRole {
                try await userManagementService.updateUserRole(
                    userId: user.id,
                    newRole: selectedRole
                )
            }
            
            await MainActor.run {
                successMessage = "User updated successfully!"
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
}

#Preview {
    UserEditSheet(
        user: User(
            id: UUID(),
            email: "john.doe@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .employee
        ),
        currentUser: User(
            id: UUID(),
            email: "admin@example.com",
            firstName: "Admin",
            lastName: "User",
            role: .admin
        ),
        onUserUpdated: { }
    )
} 