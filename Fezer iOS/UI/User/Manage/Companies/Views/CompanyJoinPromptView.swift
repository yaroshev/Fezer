import SwiftUI

/// Presented when the user opens a company invitation link.
/// Accepts the invitation via RPC and shows the result.
struct CompanyJoinPromptView: View {
    let token: String
    var onDismiss: () -> Void

    @State private var isProcessing = true
    @State private var result: InvitationAcceptResult?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                if isProcessing {
                    processingView
                } else if let result, result.success {
                    successView(result)
                } else {
                    errorView
                }

                Spacer()
            }
            .padding(24)
            .navigationTitle("Join Company")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { onDismiss(); dismiss() }
                }
            }
            .task { await accept() }
        }
    }

    private var processingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Joining...")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    private func successView(_ result: InvitationAcceptResult) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text("Welcome!")
                .font(.title.weight(.bold))

            if let companyName = result.company_name {
                Text("You've joined \(companyName)")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            if let role = result.role {
                HStack(spacing: 6) {
                    Image(systemName: "person.badge.shield.checkmark")
                    Text("Role: \(role.capitalized)")
                }
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.blue.opacity(0.1))
                .clipShape(Capsule())
            }

            if let teamName = result.team_name {
                HStack(spacing: 6) {
                    Image(systemName: "person.2.fill")
                    Text("Team: \(teamName)")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            Button {
                onDismiss()
                dismiss()
            } label: {
                Text("Get Started")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.top, 8)
        }
    }

    private var errorView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text("Could Not Join")
                .font(.title3.weight(.semibold))

            Text(error ?? result?.error ?? "The invitation may be expired or invalid.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                onDismiss()
                dismiss()
            } label: {
                Text("Close")
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color(.tertiarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private func accept() async {
        guard AuthManager.shared.isAuthenticated else {
            error = "You must be signed in to accept an invitation."
            isProcessing = false
            return
        }

        do {
            result = try await CompanyInvitationService.shared.acceptInvitation(token: token)
            if result?.success == true {
                await PermissionEngine.shared.load()
            }
        } catch {
            self.error = error.localizedDescription
        }
        isProcessing = false
    }
}
