import SwiftUI

struct TaskInvitePromptView: View {
    let token: String
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var invite: TaskShareInvite?
    @State private var inviterName: String?
    @State private var taskTitle: String?
    @State private var showTaskAfterAccept = false
    @State private var acceptedTaskId: UUID?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var auth = AuthManager.shared
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Image(systemName: "envelope.open.fill").font(.system(size: 48)).foregroundColor(.blue)
                Text(inviteTitle)
                    .font(.title3).fontWeight(.semibold)
                    .multilineTextAlignment(.center)
                if let inviterName = inviterName, let taskTitle = taskTitle {
                    Text("\(inviterName) invited you to ‘\(taskTitle)’ in Fezer.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    Text("Accept to add this task to your Shared with Me list.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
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
            .task { await loadInviteDetails() }
            .sheet(isPresented: $showTaskAfterAccept, onDismiss: { dismiss() }) {
                if let id = acceptedTaskId {
                    TaskDeepLinkLoaderView(taskId: id) { showTaskAfterAccept = false }
                }
            }
        }
    }
    
    private var inviteTitle: String {
        "You were invited to a task"
    }
    
    private func accept() async {
        guard let user = auth.currentUser else {
            errorMessage = "Please sign in first"
            // Keep token persisted so user can come back after login
            UserDefaults.standard.set(token, forKey: "pendingInviteToken")
            return
        }
        isLoading = true
        do {
            try await TaskShareService.shared.acceptInvite(token: token, by: user.id)
            UserDefaults.standard.removeObject(forKey: "pendingInviteToken")
            // Try to immediately open the shared task
            if let invite = try? await TaskShareService.shared.fetchInvite(token: token) {
                acceptedTaskId = invite.taskId
                showTaskAfterAccept = true
            } else {
                dismiss()
            }
            isLoading = false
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
            UserDefaults.standard.removeObject(forKey: "pendingInviteToken")
            dismiss()
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    private func loadInviteDetails() async {
        do {
            let data = try await TaskShareService.shared.fetchInvite(token: token)
            invite = data
            if let task = try? await TaskService.shared.fetchTask(id: data.taskId) {
                taskTitle = task.title
            }
            if let inviter = try? await SupabaseService.shared.fetchUserById(userId: data.inviterId.uuidString) {
                inviterName = inviter.displayName
            }
        } catch {
            // Optional enrichment; ignore failures gracefully
        }
    }
}



