import SwiftUI

struct InviteUsersSheet: View {
    let task: TaskDetailed
    @Environment(\.dismiss) private var dismiss
    @State private var email: String = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Invite by email")) {
                    TextField("name@example.com", text: $email)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                if let error = errorMessage {
                    Section { Text(error).foregroundColor(.red) }
                }
                Section {
                    Button {
                        Task { await sendInvite() }
                    } label: {
                        if isSending { ProgressView() } else { Text("Send Invite") }
                    }
                    .disabled(isSending || !isValidEmail(email))
                }
            }
            .navigationTitle("Invite to Task")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() } } }
        }
    }
    
    private func isValidEmail(_ e: String) -> Bool {
        let trimmed = e.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count > 5
    }
    
    private func sendInvite() async {
        isSending = true
        errorMessage = nil
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let actorId = AuthManager.shared.currentUser?.id else {
            errorMessage = "Please sign in first"
            isSending = false
            return
        }
        do {
            guard let user = try await Store.shared.lookupUserByEmail(trimmed) else {
                errorMessage = "No Fezer account found for this email."
                isSending = false
                return
            }
            try await Store.shared.shareTask(taskId: task.id, with: user.id, by: actorId)
            let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
            if let url = URL(string: base)?.appendingPathComponent("task").appendingPathComponent(task.id.uuidString) {
                let message = "Hi, I would like to invite you to work with me on \(task.title). Please click the link below and accept the invite. Looking forward to working with you."
                let av = UIActivityViewController(activityItems: [message, url], applicationActivities: nil)
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let root = scene.keyWindow?.rootViewController {
                    root.present(av, animated: true)
                }
            }
            isSending = false
            dismiss()
        } catch {
            isSending = false
            errorMessage = error.localizedDescription
        }
    }
}




