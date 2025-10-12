import SwiftUI

struct TaskInvitePromptView: View {
    let token: String
    @State private var isLoading = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var auth = AuthManager.shared
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Image(systemName: "envelope.open.fill").font(.system(size: 48)).foregroundColor(.blue)
                Text(inviteTitle)
                    .font(.title3).fontWeight(.semibold)
                    .multilineTextAlignment(.center)
                Text("Accept to add this task to your Shared with Me list.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                if let error = errorMessage {
                    Text(error).font(.footnote).foregroundColor(.red)
                }
                HStack(spacing: 12) {
                    Button(role: .cancel) { Task { await decline() } } label: {
                        Text("Decline")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button { Task { await accept() } } label: {
                        if isLoading { ProgressView().tint(.white) } else { Text("Accept") }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isLoading)
                }
                .padding(.top, 8)
                Spacer()
            }
            .padding(20)
            .navigationTitle("Task Invite")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    private var inviteTitle: String {
        "You were invited to a task"
    }
    
    private func accept() async {
        guard let user = auth.currentUser else {
            errorMessage = "Please sign in first"
            return
        }
        isLoading = true
        do {
            try await TaskShareService.shared.acceptInvite(token: token, by: user.id)
            isLoading = false
            dismiss()
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    private func decline() async {
        isLoading = true
        do {
            try await TaskShareService.shared.declineInvite(token: token)
            isLoading = false
            dismiss()
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
}



