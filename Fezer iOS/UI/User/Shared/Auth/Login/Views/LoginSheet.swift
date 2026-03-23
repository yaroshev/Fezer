import SwiftUI
import UIKit

struct LoginSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var authManager = AuthManager.shared
    @State private var email = ""
    @State private var password = ""
    @State private var isSendingReset = false
    @State private var showResetSent = false
    @State private var resetError: String?
    @State private var showAppleConsentDialog = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                Text("Welcome Back")
                    .font(.largeTitle.bold())
                    .padding(.top, 40)
                
                VStack(spacing: 20) {
                    TextField("Email", text: $email)
                        .accessibilityIdentifier("emailField")
                        .textContentType(.emailAddress)
                        .autocapitalization(.none)
                        .textFieldStyle(ModernTextFieldStyle())
                    
                    SecureField("Password", text: $password)
                        .accessibilityIdentifier("passwordField")
                        .textContentType(.password)
                        .textFieldStyle(ModernTextFieldStyle())
                }
                .padding(.horizontal)
                
                // Row with Login button (flex) + social icons aligned
                HStack(spacing: 16) {
                    Button {
                        Task {
                            await authManager.signIn(email: email, password: password)
                        }
                    } label: {
                        if authManager.isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .frame(maxWidth: .infinity)
                                .padding()
                        } else {
                            Text("Login")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                    }
                    .accessibilityIdentifier("loginButton")
                    .background(isValidInput ? Color.blue : Color.gray.opacity(0.5))
                    .foregroundColor(.white)
                    .cornerRadius(15)
                    .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 5)
                    .disabled(authManager.isLoading || !isValidInput)

                    SocialIconButton(assetName: "Google", fallbackSystemName: "globe") {
                        Task { await authManager.signInWithGoogle() }
                    }
                    .disabled(authManager.isLoading)

                    SocialIconButton(assetName: nil, fallbackSystemName: "apple.logo") {
                        showAppleConsentDialog = true
                    }
                    .disabled(authManager.isLoading)
                }
                .padding(.horizontal)
                
                // Trouble signing in → send password reset
                Button {
                    Task { await sendPasswordReset() }
                } label: {
                    if isSendingReset {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle())
                    } else {
                        Text("Trouble signing in?")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .disabled(!isValidEmail || isSendingReset || authManager.isLoading)
                .foregroundColor(isValidEmail ? .blue : .gray)
                
                if let error = authManager.error {
                    Text(error.localizedDescription)
                        .foregroundColor(.red)
                        .font(.subheadline)
                        .padding(.top, 10)
                }
                
                Spacer()
            }
            .padding()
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
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onChange(of: authManager.isAuthenticated) { oldValue, newValue in
            if newValue {
                dismiss()
            }
        }
        .alert("Reset link sent", isPresented: $showResetSent) {
            Button("OK") { }
        } message: {
            Text("We've emailed a password reset link to \(email). Check your inbox.")
        }
        .alert("Couldn't send reset link", isPresented: .constant(resetError != nil)) {
            Button("OK") { resetError = nil }
        } message: {
            Text(resetError ?? "Unknown error")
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
        return !email.isEmpty && !password.isEmpty && email.contains("@")
    }
    
    private var isValidEmail: Bool {
        return !email.isEmpty && email.contains("@")
    }
    
    private func sendPasswordReset() async {
        guard isValidEmail else { return }
        isSendingReset = true
        resetError = nil
        defer { isSendingReset = false }
        do {
            try await EmailService.shared.sendPasswordResetEmail(to: email)
            showResetSent = true
        } catch {
            resetError = error.localizedDescription
        }
    }
}

struct ModernTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding()
            .background(Color(UIColor.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
            )
            .cornerRadius(10)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Social Icon Button (rounded square)
private struct SocialIconButton: View {
    var assetName: String?
    var fallbackSystemName: String
    var action: () -> Void

    private var icon: Image {
        if let name = assetName, UIImage(named: name) != nil {
            return Image(name)
        }
        return Image(systemName: fallbackSystemName)
    }

    var body: some View {
        Button(action: action) {
            icon
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
                .frame(width: 56, height: 56)
                .background(Color(UIColor.secondarySystemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
                )
                .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(assetName ?? fallbackSystemName)
    }
}

#Preview {
    LoginSheet()
}