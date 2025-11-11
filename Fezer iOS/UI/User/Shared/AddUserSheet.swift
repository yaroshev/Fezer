import SwiftUI

struct AddUserSheet: View {
    let currentUser: User
    var onCreated: () -> Void = {}
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManager = UserManagementService.shared
    
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var role: User.UserRole = .user
    @State private var isSaving = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Position details")) {
                    TextField("First name", text: $firstName)
                    TextField("Last name", text: $lastName)
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    Picker("Role", selection: $role) {
                        ForEach(User.UserRole.allCases, id: \.self) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                }
                if let err = errorMessage {
                    Section { Text(err).foregroundColor(.red) }
                }
            }
            .navigationTitle("Add Position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { Task { await save() } } label: { isSaving ? AnyView(ProgressView()) : AnyView(Text("Save")) }
                        .disabled(!isValid || isSaving)
                }
            }
        }
    }
    
    private var isValid: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty &&
        email.contains("@") && email.contains(".")
    }
    
    private func save() async {
        isSaving = true
        errorMessage = nil
        do {
            let _ = try await userManager.createUser(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                role: role
            )
            isSaving = false
            onCreated()
            dismiss()
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
        }
    }
}


