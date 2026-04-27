import SwiftUI

struct CompanyInviteSheet: View {
    let company: Company
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var selectedRole = "member"
    @State private var isAdding = false
    @State private var addedUser: User?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                if let user = addedUser {
                    successSection(user)
                } else {
                    configSection
                }
            }
            .navigationTitle("Invite to \(company.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    // MARK: - Config

    private var configSection: some View {
        Group {
            Section("Add Member") {
                TextField("Email address", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .autocapitalization(.none)
            }

            Section("Role") {
                Picker("Role", selection: $selectedRole) {
                    Text("Member").tag("member")
                    Text("Admin").tag("admin")
                    Text("Viewer").tag("viewer")
                }
            }

            Section {
                Button(action: addMember) {
                    HStack {
                        if isAdding { ProgressView().tint(.white) }
                        Text("Add Member")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(isAdding || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let error {
                Section {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            }
        }
    }

    // MARK: - Success

    private func successSection(_ user: User) -> some View {
        Section {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)

                Text("Member Added")
                    .font(.title3.weight(.semibold))

                VStack(spacing: 8) {
                    Text(user.displayName)
                        .font(.headline)
                    Text(user.email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Added as \(selectedRole)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    addedUser = nil
                    email = ""
                    error = nil
                } label: {
                    Text("Add Another")
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(.vertical, 8)
        }
    }

    // MARK: - Actions

    private func addMember() {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isAdding = true
        error = nil

        Task {
            do {
                guard let user = try await Store.shared.lookupUserByEmail(trimmed) else {
                    error = "No account found for \(trimmed). The user must create an account first."
                    isAdding = false
                    return
                }

                let role = OrgRole(rawValue: selectedRole) ?? .member
                try await Store.shared.insertMember(orgId: company.id, userId: user.id, role: role)
                addedUser = user
            } catch {
                self.error = error.localizedDescription
            }
            isAdding = false
        }
    }
}
