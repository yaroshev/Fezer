import SwiftUI
import UIKit

struct LoginSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var authManager = AuthManager.shared
    @State private var email = ""
    @State private var password = ""
    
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
                        .onChange(of: email) { _, newValue in
                            print("DEBUG: Email changed to: \(newValue)")
                        }
                    
                    SecureField("Password", text: $password)
                        .accessibilityIdentifier("passwordField")
                        .textContentType(.password)
                        .textFieldStyle(ModernTextFieldStyle())
                        .onChange(of: password) { _, newValue in
                            print("DEBUG: Password changed to: \(newValue.isEmpty ? "empty" : "[password hidden]")")
                        }
                }
                .padding(.horizontal)
                
                // Row with Login button (flex) + social icons aligned
                HStack(spacing: 16) {
                    Button {
                        print("DEBUG: BUTTON TAPPED - DIRECT IMPLEMENTATION")
                        Task {
                            print("DEBUG: Starting direct login task")
                            await authManager.signIn(email: email, password: password)
                            print("DEBUG: Direct login task completed")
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
                        Task { await authManager.signInWithApple() }
                    }
                    .disabled(authManager.isLoading)
                }
                .padding(.horizontal)
                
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
    }
    
    private var isValidInput: Bool {
        let valid = !email.isEmpty && !password.isEmpty && email.contains("@")
        print("DEBUG: isValidInput called, result = \(valid), email = \(email.isEmpty ? "empty" : "not empty"), password = \(password.isEmpty ? "empty" : "not empty")")
        return valid
    }
    
    private func handleLogin() {
        print("DEBUG: handleLogin called - will attempt login with email: \(email)")
        Task {
            print("DEBUG: Login Task starting")
            await authManager.signIn(email: email, password: password)
            print("DEBUG: Login Task completed, isAuthenticated = \(authManager.isAuthenticated), error = \(String(describing: authManager.error))")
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