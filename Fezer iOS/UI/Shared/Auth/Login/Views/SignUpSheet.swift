import SwiftUI

struct MinimalSignUpSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var authManager = AuthManager.shared
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var phoneNumber = ""
    @State private var showAppleConsentDialog = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Text("Create your account")
                    .font(.largeTitle.bold())
                    .padding(.top, 24)
                    .multilineTextAlignment(.center)

                // Verification message removed; property no longer exists on AuthManager
                
                VStack(spacing: 12) {
                    // Google
                    Button {
                        Task { await authManager.signInWithGoogle() }
                    } label: {
                        HStack(spacing: 12) {
                            Image("Google")
                                .renderingMode(.original)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 28)
                            Text("Continue with Google")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(UIColor.secondarySystemBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
                        )
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                    }
                    
                    // Apple
                    Button {
                        showAppleConsentDialog = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "apple.logo")
                            Text("Continue with Apple")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(UIColor.secondarySystemBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
                        )
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal)
                
                HStack {
                    Rectangle().frame(height: 1).foregroundColor(Color(UIColor.systemGray4))
                    Text("or")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Rectangle().frame(height: 1).foregroundColor(Color(UIColor.systemGray4))
                }
                .padding(.horizontal)
                
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        TextField("First name", text: $firstName)
                            .textContentType(.givenName)
                            .autocapitalization(.words)
                            .textFieldStyle(ModernTextFieldStyle())
                        TextField("Last name", text: $lastName)
                            .textContentType(.familyName)
                            .autocapitalization(.words)
                            .textFieldStyle(ModernTextFieldStyle())
                    }

                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                        .textFieldStyle(ModernTextFieldStyle())
                    
                    TextField("Phone (optional)", text: $phoneNumber)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                        .textFieldStyle(ModernTextFieldStyle())

                    SecureField("Password", text: $password)
                        .textContentType(.newPassword)
                        .textFieldStyle(ModernTextFieldStyle())

                    SecureField("Confirm password", text: $confirmPassword)
                        .textContentType(.newPassword)
                        .textFieldStyle(ModernTextFieldStyle())
                }
                .padding(.horizontal)
                
                Button {
                    Task {
                        await authManager.signUp(
                            email: email.trimmed,
                            password: password,
                            firstName: firstName.trimmedIfNotEmpty,
                            lastName: lastName.trimmedIfNotEmpty,
                            phoneNumber: phoneNumber.trimmedIfNotEmpty
                        )
                    }
                } label: {
                    if authManager.isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        Text("Sign Up")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                .background(isValidInput ? Color.blue : Color.gray.opacity(0.5))
                .foregroundColor(.white)
                .cornerRadius(15)
                .padding(.horizontal)
                .disabled(authManager.isLoading || !isValidInput)
                
                if let error = authManager.error {
                    Text(error.localizedDescription)
                        .foregroundColor(.red)
                        .font(.subheadline)
                        .padding(.top, 6)
                }
                
                Spacer()
            }
            .background(Color(UIColor.systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.blue)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onChange(of: authManager.isAuthenticated) { _, newValue in
            debugLog("MinimalSignUpSheet: isAuthenticated changed -> \(newValue)")
            if newValue { 
                debugLog("MinimalSignUpSheet: Dismissing sign-up sheet after auth success")
                dismiss() 
            }
        }
        .confirmationDialog("Share your info with Fezer?", isPresented: $showAppleConsentDialog) {
            Button("Share name and email") {
                Task { await authManager.signInWithAppleNative(shareProfile: true) }
            }
            Button("Not now") {
                Task { await authManager.signInWithApple() }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Share your name and email to personalize your profile.")
        }
    }
    
    private var isValidInput: Bool {
        let emailOk = email.contains("@") && email.contains(".")
        let pwOk = password.count >= 8
        let confirmOk = confirmPassword == password && !confirmPassword.isEmpty
        return emailOk && pwOk && confirmOk
    }
}

#Preview {
    MinimalSignUpSheet()
}


