import SwiftUI

struct RequestAccessSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let accessRequestService = AccessRequestService.shared
    
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var phoneNumber = ""
    @State private var selectedRole = UserRole.user
    @State private var message = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    @State private var successMessage: String? = nil
    
    private enum UserRole: String, CaseIterable, Identifiable {
        case user = "user"
        
        var id: String { rawValue }
        
        var displayName: String {
            switch self {
            case .user:
                return "User"
            }
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 32) {
                    Text("Request Access")
                        .font(.largeTitle.bold())
                        .padding(.top, 40)
                    
                    VStack(spacing: 20) {
                        TextField("First Name", text: $firstName)
                            .textContentType(.givenName)
                            .textFieldStyle(ModernTextFieldStyle())
                        
                        TextField("Last Name", text: $lastName)
                            .textContentType(.familyName)
                            .textFieldStyle(ModernTextFieldStyle())
                        
                        TextField("Email", text: $email)
                            .textContentType(.emailAddress)
                            .autocapitalization(.none)
                            .keyboardType(.emailAddress)
                            .textFieldStyle(ModernTextFieldStyle())
                        
                        TextField("Phone Number", text: $phoneNumber)
                            .textContentType(.telephoneNumber)
                            .keyboardType(.phonePad)
                            .textFieldStyle(ModernTextFieldStyle())
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Requested Role")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            
                            Menu {
                                ForEach(UserRole.allCases) { role in
                                    Button {
                                        selectedRole = role
                                    } label: {
                                        HStack {
                                            Text(role.displayName)
                                            if selectedRole == role {
                                                Spacer()
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack {
                                    Text(selectedRole.displayName)
                                        .foregroundColor(.primary)
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .background(Color(UIColor.secondarySystemBackground))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
                                )
                                .cornerRadius(10)
                                .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Message / Reference Contact (Optional)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            
                            TextField("Enter any additional information or reference contact...", text: $message, axis: .vertical)
                                .textFieldStyle(ModernTextFieldStyle())
                                .lineLimit(3...6)
                        }
                    }
                    .padding(.horizontal)
                    
                    Button {
                        if isValidInput {
                            Task {
                                await submitRequest()
                            }
                        }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .frame(maxWidth: .infinity)
                                .padding()
                        } else {
                            Text("Submit Request")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                    }
                    .background(isValidInput ? Color.blue : Color.gray.opacity(0.5))
                    .foregroundColor(.white)
                    .cornerRadius(15)
                    .padding(.horizontal)
                    .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 5)
                    .disabled(isSubmitting || !isValidInput)
                    
                    if let error = errorMessage {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.subheadline)
                            .padding(.horizontal)
                            .multilineTextAlignment(.center)
                    }
                    
                    if let success = successMessage {
                        Text(success)
                            .foregroundColor(.green)
                            .font(.subheadline)
                            .padding(.horizontal)
                            .multilineTextAlignment(.center)
                    }
                    
                    Spacer(minLength: 40)
                }
            }
            .background(Color(UIColor.systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(.blue)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            // Test database connectivity when sheet appears (for debugging)
            Task {
                do {
                    try await accessRequestService.testDatabaseConnection()
                    debugLog("RequestAccessSheet: Database connection test passed on appear")
                } catch {
                    debugLog("RequestAccessSheet: Database connection test failed on appear: \(error)")
                }
            }
        }
    }
    
    private var isValidInput: Bool {
        !firstName.isEmpty && 
        !lastName.isEmpty && 
        !email.isEmpty && 
        email.contains("@") &&
        !phoneNumber.isEmpty
    }
    
    private func submitRequest() async {
        isSubmitting = true
        errorMessage = nil
        successMessage = nil
        
        do {
            // First test database connection
            debugLog("RequestAccessSheet: Testing database connection...")
            try await accessRequestService.testDatabaseConnection()
            debugLog("RequestAccessSheet: Database connection successful, proceeding with insert...")
            
            try await accessRequestService.submitAccessRequest(
                firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                phoneNumber: phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                requestedRole: selectedRole.rawValue,
                message: message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : message.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            
            successMessage = "Request submitted successfully. We'll contact you soon."
            
            // Auto-dismiss after a delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                dismiss()
            }
            
        } catch {
            debugLog("RequestAccessSheet: Error during submission: \(error)")
            
            if let accessError = error as? AccessRequestError {
                errorMessage = accessError.localizedDescription
            } else {
                // Show more detailed error information for debugging
                errorMessage = "Error: \(error.localizedDescription)"
            }
        }
        
        isSubmitting = false
    }
}

#Preview {
    RequestAccessSheet()
} 