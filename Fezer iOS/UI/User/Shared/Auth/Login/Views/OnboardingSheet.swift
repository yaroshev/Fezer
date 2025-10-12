import SwiftUI

struct OnboardingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var accessRequestService = AccessRequestService.shared

    enum Persona: String, CaseIterable, Identifiable {
        case individual
        case organization
        var id: String { rawValue }
        var label: String {
            switch self {
            case .individual: return "Individual"
            case .organization: return "Organization"
            }
        }
    }

    @State private var step: Int = 0
    @State private var persona: Persona? = nil

    // Rapport + shared fields
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var phone: String = ""

    // Individual specific
    @State private var rolePreference: String = "user" // user, developer

    // Organization specific
    @State private var orgName: String = ""
    @State private var orgSize: String = "1-10"
    @State private var yourRoleInOrg: String = "Owner"

    // Parallel info collection (lightweight)
    @State private var note: String = ""

    @State private var isSubmitting = false
    @State private var errorMessage: String? = nil
    @State private var successMessage: String? = nil

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                content
                submitBar
            }
            .background(Color(UIColor.systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if step > 0 {
                        Button("Back") { withAnimation { step -= 1 } }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.blue)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            Task { try? await accessRequestService.testDatabaseConnection() }
        }
    }

    @ViewBuilder private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                switch step {
                case 0:
                    Text("Would you like access as an Individual or Organization?")
                        .font(.title2.bold())
                        .padding(.top, 32)
                    personaPicker
                    rapportBlock
                case 1:
                    if persona == .individual { individualForm } else { organizationForm }
                    parallelInfo
                default:
                    EmptyView()
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
    }

    private var personaPicker: some View {
        HStack(spacing: 12) {
            selectableCard(title: "Individual", subtitle: "Freelancer or employee", isSelected: persona == .individual) {
                withAnimation { persona = .individual }
            }
            selectableCard(title: "Organization", subtitle: "Company or team", isSelected: persona == .organization) {
                withAnimation { persona = .organization }
            }
        }
    }

    private func selectableCard(title: String, subtitle: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color(UIColor.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color(UIColor.separator).opacity(0.5), lineWidth: isSelected ? 2 : 1)
            )
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var rapportBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Let’s get you set up.")
                .font(.title3.weight(.semibold))
            Text("We’ll tailor Fezer for your needs while we collect just the essentials.")
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField("First name", text: $firstName)
                .textContentType(.givenName)
                .textFieldStyle(ModernTextFieldStyle())
            TextField("Last name", text: $lastName)
                .textContentType(.familyName)
                .textFieldStyle(ModernTextFieldStyle())
            TextField("Work email", text: $email)
                .textContentType(.emailAddress)
                .autocapitalization(.none)
                .keyboardType(.emailAddress)
                .textFieldStyle(ModernTextFieldStyle())
            TextField("Phone", text: $phone)
                .textContentType(.telephoneNumber)
                .keyboardType(.phonePad)
                .textFieldStyle(ModernTextFieldStyle())

            Button(action: { withAnimation { step = 1 } }) {
                Text("Continue")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .background(isRapportValid ? Color.blue : Color.gray.opacity(0.5))
            .foregroundColor(.white)
            .cornerRadius(12)
            .disabled(!isRapportValid)
        }
        .padding(.top, 8)
    }

    private var individualForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tell us about your work")
                .font(.title3.weight(.semibold))
            Menu {
                roleOption("User")
                roleOption("Developer")
            } label: { pickerLabel(rolePreference.capitalized) }
            .buttonStyle(PlainButtonStyle())
        }
    }

    private func roleOption(_ value: String) -> some View {
        Button(action: { rolePreference = value.lowercased() }) {
            HStack {
                Text(value)
                if rolePreference.lowercased() == value.lowercased() { Spacer(); Image(systemName: "checkmark") }
            }
        }
    }

    private func pickerLabel(_ text: String) -> some View {
        HStack { Text(text).foregroundColor(.primary); Spacer(); Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundColor(.secondary) }
            .padding()
            .background(Color(UIColor.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(UIColor.separator).opacity(0.5), lineWidth: 1)
            )
            .cornerRadius(10)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }

    private var organizationForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tell us about your organization")
                .font(.title3.weight(.semibold))
            TextField("Organization name", text: $orgName)
                .textFieldStyle(ModernTextFieldStyle())
            Menu {
                orgSizeOption("1-10")
                orgSizeOption("11-50")
                orgSizeOption("51-200")
                orgSizeOption("200+")
            } label: { pickerLabel(orgSize) }
            .buttonStyle(PlainButtonStyle())

            TextField("Your role (e.g., Owner, PM)", text: $yourRoleInOrg)
                .textFieldStyle(ModernTextFieldStyle())
        }
    }

    private func orgSizeOption(_ value: String) -> some View {
        Button(action: { orgSize = value }) {
            HStack { Text(value); if orgSize == value { Spacer(); Image(systemName: "checkmark") } }
        }
    }

    private var parallelInfo: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Anything else we should know?")
                .font(.headline)
            TextField("Note (optional)", text: $note, axis: .vertical)
                .textFieldStyle(ModernTextFieldStyle())
                .lineLimit(3...6)
            if let error = errorMessage {
                Text(error).foregroundColor(.red).font(.subheadline)
            }
            if let success = successMessage {
                Text(success).foregroundColor(.green).font(.subheadline)
            }
        }
        .padding(.top, 8)
    }

    private var submitBar: some View {
        VStack(spacing: 12) {
            Divider()
            HStack {
                Spacer()
                Button(action: submit) {
                    if isSubmitting { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)) } else { Text("Submit") }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(canSubmit ? Color.blue : Color.gray.opacity(0.5))
                .foregroundColor(.white)
                .cornerRadius(12)
                .disabled(!canSubmit || isSubmitting)
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
        }
        .background(Color(UIColor.systemBackground))
    }

    private var isRapportValid: Bool {
        !firstName.isEmpty && !lastName.isEmpty && email.contains("@") && !phone.isEmpty && persona != nil
    }

    private var canSubmit: Bool {
        guard isRapportValid else { return false }
        if persona == .individual {
            return !rolePreference.isEmpty
        } else {
            return !orgName.isEmpty && !orgSize.isEmpty && !yourRoleInOrg.isEmpty
        }
    }

    private func submit() {
        guard canSubmit else { return }
        isSubmitting = true
        errorMessage = nil
        successMessage = nil

        Task {
            do {
                let requestedRole = rolePreference.lowercased()
                var composedMessage: String = note
                if persona == .organization {
                    let orgInfo = "Org: \(orgName), Size: \(orgSize), Your role: \(yourRoleInOrg)"
                    composedMessage = composedMessage.isEmpty ? orgInfo : "\(orgInfo) | \(composedMessage)"
                }

                try await accessRequestService.submitAccessRequest(
                    firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                    lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                    email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                    phoneNumber: phone.trimmingCharacters(in: .whitespacesAndNewlines),
                    requestedRole: requestedRole,
                    message: composedMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : composedMessage.trimmingCharacters(in: .whitespacesAndNewlines)
                )

                await MainActor.run {
                    successMessage = "Request submitted. We’ll reach out shortly."
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { dismiss() }
            } catch {
                await MainActor.run {
                    if let e = error as? AccessRequestError {
                        errorMessage = e.localizedDescription
                    } else {
                        errorMessage = error.localizedDescription
                    }
                }
            }

            await MainActor.run { isSubmitting = false }
        }
    }
}

#Preview {
    OnboardingSheet()
}


