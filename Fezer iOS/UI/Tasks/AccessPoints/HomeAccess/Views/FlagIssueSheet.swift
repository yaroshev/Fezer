import SwiftUI

struct FlagIssueSheet: View {
    let task: TaskDetailed
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManagerService.shared
    @StateObject private var authManager = AuthManager.shared
    
    @State private var issueDescription = ""
    @State private var selectedIssueType = IssueType.other
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    
    enum IssueType: String, CaseIterable {
        case blockedByOthers = "Blocked by Others"
        case needsInformation = "Needs Information"
        case technicalIssue = "Technical Issue"
        case resourceConstraint = "Resource Constraint"
        case scopeIssue = "Scope Issue"
        case other = "Other"
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Issue Details")) {
                    Picker("Issue Type", selection: $selectedIssueType) {
                        ForEach(IssueType.allCases, id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    
                    TextField("Describe the issue...", text: $issueDescription, axis: .vertical)
                        .lineLimit(4...10)
                }
                
                Section {
                    Button(action: {
                        Task {
                            await submitIssue()
                        }
                    }) {
                        HStack {
                            if isSubmitting {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Text("Submit Issue")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundColor(.white)
                    }
                    .listRowBackground(Color.red)
                    .disabled(issueDescription.isEmpty || isSubmitting)
                }
            }
            .navigationTitle("Flag Issue")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") { dismiss() }
            )
            .alert("Error", isPresented: .constant(errorMessage != nil)) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
    
    private func submitIssue() async {
        guard let currentUser = authManager.currentUser else { return }
        isSubmitting = true
        
        let issueContent = """
        Issue Type: \(selectedIssueType.rawValue)
        
        \(issueDescription)
        """
        
        do {
            guard let obj = try await Store.shared.object(id: task.id) else {
                errorMessage = "Task not found."
                isSubmitting = false
                return
            }
            let evt = Evt(
                objectId: task.id,
                orgId: obj.orgId,
                type: V2EventType.comment.rawValue,
                actorId: currentUser.id,
                payload: ["content": .string(issueContent)]
            )
            try await Store.shared.insert(evt)
            dismiss()
        } catch {
            errorMessage = "Failed to submit issue: \(error.localizedDescription)"
            isSubmitting = false
        }
    }
} 