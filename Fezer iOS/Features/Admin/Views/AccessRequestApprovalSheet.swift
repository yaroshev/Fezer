import SwiftUI

struct AccessRequestApprovalSheet: View {
    let request: AccessRequest
    let currentUser: User
    let onRequestProcessed: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    
    @State private var selectedRole: User.UserRole = .employee
    @State private var isProcessing = false
    @State private var isLoadingDetails = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    var body: some View {
        VStack(spacing: 0) {
            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Request Details
                    requestDetailsSection
                    
                    // Role Selection (now a dropdown)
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
        .navigationTitle("Review Request")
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
                if isProcessing {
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
                // Removed dismiss() - let user stay in the view to process more requests
            }
        } message: {
            Text(successMessage ?? "")
        }
        .onAppear {
            print("AccessRequestApprovalSheet: onAppear called for request: \(request.id)")
            // Initialize the selected role based on the request
            selectedRole = User.UserRole(rawValue: request.requestedRole) ?? .employee
            print("AccessRequestApprovalSheet: Initialized with role: \(selectedRole)")
        }
    }
    
    // MARK: - Request Details Section
    
    private var requestDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Request Details")
                .font(.headline)
                .fontWeight(.semibold)
            
            VStack(spacing: 12) {
                AccessRequestDetailRow(label: "Name", value: request.displayName)
                AccessRequestDetailRow(label: "Email", value: request.email)
                
                if let phoneNumber = request.phoneNumber {
                    AccessRequestDetailRow(label: "Phone", value: phoneNumber)
                }
                
                AccessRequestDetailRow(label: "Requested Role", value: request.requestedRole.capitalized)
                AccessRequestDetailRow(label: "Submitted", value: request.formattedCreatedAt)
                
                // Message section with better alignment
                if let message = request.message, !message.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Message")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        
                        Text(message)
                            .font(.body)
                            .foregroundColor(.primary)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                    }
                    .padding(.top, 4)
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
    
    // MARK: - Role Description Helper
    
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
    

    
    // MARK: - Action Buttons Section
    
    private var actionButtonsSection: some View {
        HStack(spacing: 12) {
            // Deny Button
            Button {
                Task {
                    await denyRequest()
                }
            } label: {
                HStack {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                    
                    Text("Deny")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(Color.red)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(isProcessing)
            
            // Approve Button
            Button {
                Task {
                    await approveRequest()
                }
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                    
                    Text("Approve")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(isProcessing)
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
                
                Text("Processing request...")
                    .font(.headline)
                    .foregroundColor(.white)
            }
            .padding(32)
            .background(Color.black.opacity(0.8))
            .cornerRadius(16)
        }
    }
    
    // MARK: - Actions
    
    private func approveRequest() async {
        isProcessing = true
        errorMessage = nil
        
        do {
            let _ = try await accessRequestService.approveAccessRequest(
                request,
                assignedRole: selectedRole,
                adminNotes: nil, // Removed admin notes
                reviewedBy: currentUser.id,
                adminUser: currentUser
            )
            
            await MainActor.run {
                successMessage = "✅ \(request.displayName) approved as \(selectedRole.displayName)\n\n📧 Confirmation email sent to \(request.email)\n\nUser will receive an email to confirm their account and set their password."
                isProcessing = false
            }
            
            await onRequestProcessed()
            
            // Post notification to update red dots on main thread
            await MainActor.run {
                NotificationCenter.default.post(name: NotificationNames.requestProcessed, object: nil)
            }
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to approve request: \(error.localizedDescription)"
                isProcessing = false
            }
        }
    }
    
    private func denyRequest() async {
        isProcessing = true
        errorMessage = nil
        
        do {
            try await accessRequestService.denyAccessRequest(
                request,
                adminNotes: nil, // Removed admin notes
                reviewedBy: currentUser.id,
                adminUser: currentUser
            )
            
            await MainActor.run {
                successMessage = "Request has been denied"
                isProcessing = false
            }
            
            await onRequestProcessed()
            
            // Post notification to update red dots on main thread
            await MainActor.run {
                NotificationCenter.default.post(name: NotificationNames.requestProcessed, object: nil)
            }
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to deny request: \(error.localizedDescription)"
                isProcessing = false
            }
        }
    }
}

// MARK: - Supporting Views

struct AccessRequestDetailRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
            
            Text(value)
                .font(.subheadline)
                .foregroundColor(.primary)
            
            Spacer()
        }
    }
}

struct RoleSelectionRow: View {
    let role: User.UserRole
    let isSelected: Bool
    let onTap: () -> Void
    
    private var roleColor: Color {
        switch role {
        case .admin:
            return .purple
        case .developer:
            return .indigo
        case .employee:
            return .orange
        case .client:
            return .green
        }
    }
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Circle()
                    .fill(isSelected ? Color.blue : Color.clear)
                    .stroke(Color.blue, lineWidth: 2)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                            .opacity(isSelected ? 1 : 0)
                    )
                
                HStack(spacing: 8) {
                    Circle()
                        .fill(roleColor)
                        .frame(width: 12, height: 12)
                    
                    Text(role.displayName)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }
                
                Spacer()
            }
            .padding(12)
            .background(isSelected ? Color.blue.opacity(0.1) : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    AccessRequestApprovalSheet(
        request: AccessRequest(
            id: UUID(),
            firstName: "John",
            lastName: "Doe",
            email: "john.doe@example.com",
            phoneNumber: "555-1234",
            requestedRole: "employee",
            message: "I would like to request access to the system.",
            status: "pending",
            createdAt: Date(),
            reviewedAt: nil,
            reviewedBy: nil,
            adminNotes: nil
        ),
        currentUser: User(
            id: UUID(),
            email: "admin@example.com",
            firstName: "Admin",
            lastName: "User",
            role: .admin
        ),
        onRequestProcessed: { }
    )
} 