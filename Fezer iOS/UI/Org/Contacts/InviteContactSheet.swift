import SwiftUI

struct InviteContactSheet: View {
    let contact: Obj
    let orgId: UUID
    var onLinked: ((UUID) -> Void)?

    @State private var email: String
    @State private var selectedRole = "member"
    @State private var isAdding = false
    @State private var addedUser: User?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    init(contact: Obj, orgId: UUID, onLinked: ((UUID) -> Void)? = nil) {
        self.contact = contact
        self.orgId = orgId
        self.onLinked = onLinked
        _email = State(initialValue: contact.contactEmail ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if let user = addedUser {
                    successSection(user)
                } else {
                    inviteSection
                }
            }
            .navigationTitle("Invite \(contact.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var inviteSection: some View {
        Group {
            Section {
                HStack(spacing: 12) {
                    contactAvatar
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.name)
                            .font(.subheadline.weight(.medium))
                        if let role = contact.contactRole, !role.isEmpty {
                            Text(role)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("Inviting")
            } footer: {
                Text("When \(contact.name) joins Fezer, they'll take ownership of this profile — their tasks, projects, and history carry over.")
            }

            Section("Email") {
                TextField("Email address", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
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
                        Text("Invite & Link")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(isAdding || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
    }

    private func successSection(_ user: User) -> some View {
        Section {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)

                Text("Linked!")
                    .font(.title3.weight(.semibold))

                VStack(spacing: 8) {
                    Text(user.displayName)
                        .font(.headline)
                    Text(user.email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(contact.name) is now linked to this account.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button { dismiss() } label: {
                    Text("Done")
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

    private var contactAvatar: some View {
        let initials = contact.name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined()
        let colors: [Color] = [.blue, .purple, .orange, .teal, .pink, .indigo, .mint, .cyan]
        let color = colors[abs((contact.contactCompanyName ?? contact.name).hashValue) % colors.count]

        return Circle()
            .fill(color.opacity(0.15))
            .frame(width: 40, height: 40)
            .overlay {
                Text(initials.isEmpty ? "?" : initials)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
    }

    private func addMember() {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isAdding = true
        error = nil

        Task {
            do {
                guard let user = try await Store.shared.lookupUserByEmail(trimmed) else {
                    error = "No Fezer account found for \(trimmed). Ask them to create an account first, then try again."
                    isAdding = false
                    return
                }

                let alreadyMember = try await Store.shared.hasMembership(orgId: orgId, userId: user.id)
                if !alreadyMember {
                    let role = OrgRole(rawValue: selectedRole) ?? .member
                    try await Store.shared.insertMember(orgId: orgId, userId: user.id, role: role)
                }

                try await Store.shared.linkContactToUser(contact.id, userId: user.id)

                addedUser = user
                onLinked?(user.id)
            } catch {
                self.error = error.localizedDescription
            }
            isAdding = false
        }
    }
}
