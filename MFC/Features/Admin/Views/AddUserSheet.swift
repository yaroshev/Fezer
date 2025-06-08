import SwiftUI

struct AddUserSheet: View {
    let currentUser: User
    let onUserAdded: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManagementService = UserManagementService.shared
    
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var selectedRole: User.UserRole = .employee
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    private var isFormValid: Bool {
        !email.isEmpty && isValidEmail(email) && !firstName.isEmpty && !lastName.isEmpty
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // User Details Form
                    userDetailsSection
                    
                    // Role Selection
                    roleSelectionSection
                }
                .padding(20)
                .padding(.bottom, 120) // Space for fixed action buttons
            }
            
            // Fixed Action Buttons at bottom
            actionButtonsSection
                .padding(20)
                .background(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
        }
        .navigationTitle("Add User")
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
    }
    
    // MARK: - User Details Section
    
    private var userDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("User Information")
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
                    
                    TextField("Enter email address", text: $email)
                        .textFieldStyle(ModernTextFieldStyle())
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .autocorrectionDisabled()
                }
                
                if !email.isEmpty && !isValidEmail(email) {
                    Text("Please enter a valid email address")
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal, 4)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Role Selection Section
    
    private var roleSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Assign Role")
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
            }
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
            // Role description
            Text(roleDescription(for: selectedRole))
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 4)
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    // MARK: - Action Buttons Section
    
    private var actionButtonsSection: some View {
        HStack(spacing: 12) {
            // Cancel Button
            Button {
                dismiss()
            } label: {
                HStack {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                    
                    Text("Cancel")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(Color.gray)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(isCreating)
            
            // Create Button
            Button {
                Task {
                    await createUser()
                }
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                    
                    Text("Create User")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(isFormValid ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(!isFormValid || isCreating)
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
                
                Text("Creating user...")
                    .font(.headline)
                    .foregroundColor(.white)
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
    
    private func createUser() async {
        isCreating = true
        errorMessage = nil
        
        // Note: This requires the temporary policy:
        // CREATE POLICY "Test - Allow all authenticated" ON api.users FOR INSERT TO authenticated WITH CHECK (true);
        
        do {
            let newUser = try await userManagementService.createUser(
                email: email,
                firstName: firstName,
                lastName: lastName,
                role: selectedRole
            )
            
            await MainActor.run {
                successMessage = "✅ \(newUser.displayName) created as \(selectedRole.displayName)\n\n⚠️ Check console for temporary password to share with user"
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

// MARK: - Modern Text Field Style

struct ModernTextFieldStyle1: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(.systemGray4), lineWidth: 1)
            )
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
