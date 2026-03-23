import SwiftUI
import Supabase

struct ChangePasswordView: View {
	@Environment(\.dismiss) private var dismiss
	
	let userEmail: String
	
	@State private var currentPassword: String = ""
	@State private var newPassword: String = ""
	@State private var confirmPassword: String = ""
	
	@State private var isSubmitting: Bool = false
	@State private var errorMessage: String?
	@State private var showSuccess: Bool = false
	
	private var isValidNew: Bool {
		guard !newPassword.isEmpty else { return false }
		let hasMin = newPassword.count >= 8
		let hasUpper = newPassword.range(of: "[A-Z]", options: .regularExpression) != nil
		let hasLower = newPassword.range(of: "[a-z]", options: .regularExpression) != nil
		let hasDigit = newPassword.range(of: "\\d", options: .regularExpression) != nil
		let matches = newPassword == confirmPassword
		return hasMin && hasUpper && hasLower && hasDigit && matches
	}
	
	var body: some View {
		Form {
			Section(header: Text("Current Password")) {
				SecureField("Enter current password", text: $currentPassword)
					.textContentType(.password)
					.autocapitalization(.none)
					.disableAutocorrection(true)
			}
			
			Section(header: Text("New Password")) {
				SecureField("Enter new password", text: $newPassword)
					.textContentType(.newPassword)
					.autocapitalization(.none)
					.disableAutocorrection(true)
				SecureField("Confirm new password", text: $confirmPassword)
					.textContentType(.newPassword)
					.autocapitalization(.none)
					.disableAutocorrection(true)
				
				if !newPassword.isEmpty || !confirmPassword.isEmpty {
					PasswordRequirementsView(password: newPassword, confirm: confirmPassword)
				}
			}
			
			Section {
				Button {
					Task { await handleSubmit() }
				} label: {
					if isSubmitting {
						ProgressView()
					} else {
						Text("Update Password")
					}
				}
				.disabled(isSubmitting || currentPassword.isEmpty || !isValidNew)
			}
			
			if let errorMessage = errorMessage {
				Section {
					Text(errorMessage)
						.foregroundColor(.red)
				}
			}
		}
		.navigationTitle("Change Password")
		.alert("Password updated", isPresented: $showSuccess) {
			Button("OK") { dismiss() }
		} message: {
			Text("Your password has been changed successfully.")
		}
	}
	
	private func handleSubmit() async {
		errorMessage = nil
		guard isValidNew else { return }
		isSubmitting = true
		defer { isSubmitting = false }
		
		do {
			try await SupabaseService.shared.changePassword(
				email: userEmail,
				oldPassword: currentPassword,
				newPassword: newPassword
			)
			showSuccess = true
		} catch {
			errorMessage = error.localizedDescription
		}
	}
}

private struct PasswordRequirementsView: View {
	let password: String
	let confirm: String
	
	private var hasMin: Bool { password.count >= 8 }
	private var hasUpper: Bool { password.range(of: "[A-Z]", options: .regularExpression) != nil }
	private var hasLower: Bool { password.range(of: "[a-z]", options: .regularExpression) != nil }
	private var hasDigit: Bool { password.range(of: "\\d", options: .regularExpression) != nil }
	private var matches: Bool { !password.isEmpty && password == confirm }
	
	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("Password requirements")
				.font(.footnote.weight(.semibold))
				.foregroundStyle(.secondary)
			RequirementRow(text: "At least 8 characters", met: hasMin)
			RequirementRow(text: "Uppercase letter", met: hasUpper)
			RequirementRow(text: "Lowercase letter", met: hasLower)
			RequirementRow(text: "Number", met: hasDigit)
			RequirementRow(text: "Passwords match", met: matches)
		}
		.padding(.vertical, 4)
	}
}

private struct RequirementRow: View {
	let text: String
	let met: Bool
	
	var body: some View {
		HStack(spacing: 8) {
			Image(systemName: met ? "checkmark.circle.fill" : "circle")
				.foregroundColor(met ? .green : .gray)
			Text(text).font(.footnote)
				.foregroundColor(met ? .primary : .secondary)
		}
	}
}


