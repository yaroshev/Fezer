import SwiftUI

/// Manual contact entry; when a user links later (`linkContactToUser`), the profile becomes a real Fezer identity.
struct NewOrgContactSheet: View {
    let orgId: UUID
    /// When true, saved contact is tagged so it appears under Company → Clients.
    var markAsClient: Bool = false
    /// Prefills the company field (e.g. when adding someone to a named team).
    var initialCompanyName: String = ""
    /// Members directory: if email matches a Fezer user, add `org_member` and link the contact immediately.
    var promoteToOrgMemberIfUserExists: Bool = false
    /// Contractors directory: when adding under a specific contractor section, lock Company to that name.
    var lockCompanyField: Bool = false
    /// Contractors directory: names of contractor companies; used to pick or lock umbrella when saving.
    var contractorCompanyNames: [String] = []
    var onCreated: (Obj) -> Void
    var onCancel: () -> Void

    @State private var name = ""
    @State private var role = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var companyName = ""
    @State private var notes = ""
    @State private var isSaving = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Full name", text: $name)
                        .textContentType(.name)
                    TextField("Role / title", text: $role)
                    Group {
                        if lockCompanyField, !initialCompanyName.isEmpty {
                            HStack {
                                Text("Company")
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                                Text(initialCompanyName)
                                    .multilineTextAlignment(.trailing)
                            }
                        } else if contractorCompanyPicker {
                            Picker("Contractor company", selection: $companyName) {
                                ForEach(contractorCompanyNames, id: \.self) { n in
                                    Text(n).tag(n)
                                }
                            }
                        } else {
                            TextField("Company", text: $companyName)
                        }
                    }
                } header: {
                    Text("Identity")
                }

                Section {
                    TextField("Phone", text: $phone)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Reach")
                }

                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Notes")
                } footer: {
                    Text(notesFooter)
                }
            }
            .navigationTitle(markAsClient ? "New Client Contact" : "New Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .fontWeight(.semibold)
                        .disabled(isSaving || trimmedName.isEmpty)
                }
            }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
            .onAppear {
                syncCompanyFieldFromContext()
            }
        }
    }

    private func syncCompanyFieldFromContext() {
        if companyName.isEmpty, !initialCompanyName.isEmpty {
            companyName = initialCompanyName
        }
        if lockCompanyField, !initialCompanyName.isEmpty {
            companyName = initialCompanyName
        }
        if companyName.isEmpty, contractorCompanyNames.count == 1 {
            companyName = contractorCompanyNames[0]
        }
        if contractorCompanyPicker, companyName.isEmpty, let first = contractorCompanyNames.first {
            companyName = first
        }
    }

    private func promoteIfNeeded(created: Obj) async throws -> Obj {
        guard promoteToOrgMemberIfUserExists else { return created }
        let emailTrim = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !emailTrim.isEmpty else { return created }
        guard let user = try await Store.shared.lookupUserByEmail(emailTrim) else { return created }
        if try await !Store.shared.hasMembership(orgId: orgId, userId: user.id) {
            try await Store.shared.insertMember(orgId: orgId, userId: user.id, role: .member)
        }
        try await Store.shared.linkContactToUser(created.id, userId: user.id)
        return (try await Store.shared.object(id: created.id)) ?? created
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Multiple contractor orgs and no fixed prefill — pick which umbrella this person sits under.
    private var contractorCompanyPicker: Bool {
        !lockCompanyField
            && initialCompanyName.isEmpty
            && contractorCompanyNames.count > 1
    }

    private var notesFooter: String {
        if promoteToOrgMemberIfUserExists {
            return "If the email matches someone who already uses Fezer, they’re added to this organization as a member right away. Otherwise they stay a contact until they join and link."
        }
        return "When this person joins Fezer and links to this contact, their real profile replaces the placeholder and they become searchable like any member."
    }

    /// `company_name` on the contact — locked to contractor section prefill when applicable.
    private var effectiveCompanyNameForSave: String? {
        if lockCompanyField, !initialCompanyName.isEmpty {
            return initialCompanyName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        }
        return companyName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    private func save() async {
        guard !trimmedName.isEmpty else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let created = try await Store.shared.createContact(
                name: trimmedName,
                orgId: orgId,
                phone: phone.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                email: email.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                role: role.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                companyName: effectiveCompanyNameForSave,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                isClient: markAsClient,
                createdBy: AuthManager.shared.currentUser?.id
            )
            let afterMembership = try await promoteIfNeeded(created: created)
            await MainActor.run {
                onCreated(afterMembership)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
