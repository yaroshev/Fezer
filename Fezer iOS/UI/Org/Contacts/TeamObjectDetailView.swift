import SwiftUI

struct TeamObjectDetailView: View {
    @State var team: Obj
    let ownerOrgId: UUID
    var onChanged: (() -> Void)?

    @ObservedObject private var permissions = PermissionEngine.shared

    @State private var teamContacts: [Obj] = []
    @State private var isLoading = true
    @State private var isEditing = false
    @State private var showDeleteConfirm = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    private var isCompany: Bool { team.meta.bool("is_company") ?? false }

    private var canEditTeam: Bool {
        permissions.can(.teamEdit, in: .team(id: team.id))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headerCard
                contactsSection
                if canEditTeam, !isEditing {
                    deleteSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(team.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if canEditTeam {
                    if isEditing {
                        Button("Done") {
                            Task { await saveChanges() }
                        }
                        .fontWeight(.semibold)
                    } else {
                        Button { isEditing = true } label: {
                            Image(systemName: "pencil.circle")
                        }
                    }
                }
            }
        }
        .task { await loadContacts() }
        .refreshable { await loadContacts() }
        .confirmationDialog("Delete?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await deleteTeam() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently remove this \(isCompany ? "company" : "team").")
        }
        .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            if let error { Text(error) }
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isCompany ? Color.orange.opacity(0.12) : Color.teal.opacity(0.12))
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: isCompany ? "building.2.fill" : "person.3.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(isCompany ? .orange : .teal)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    if isEditing {
                        TextField("Name", text: $team.name)
                            .font(.title3.weight(.semibold))
                    } else {
                        Text(team.name)
                            .font(.title3.weight(.semibold))
                    }
                    Text(isCompany ? "Contractor Company" : "Team")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if canEditTeam, !isEditing {
                        Button {
                            isEditing = true
                        } label: {
                            Label(
                                isCompany ? "Rename company" : "Rename team",
                                systemImage: "pencil.line"
                            )
                            .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .padding(.top, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isEditing {
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "text.alignleft")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        TextField("Notes", text: editableBinding(\.notes))
                            .font(.subheadline)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            } else if let notes = team.notes, !notes.isEmpty {
                Text(notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Contacts in this team/company

    private var contactsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            OrgSectionHeader(title: "People", count: teamContacts.count)

            if isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .padding(.vertical, 24)
            } else if teamContacts.isEmpty {
                OrgEmptyState(
                    icon: "person.2",
                    title: "No people yet",
                    message: "Contacts with company name \"\(team.name)\" will appear here."
                )
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(teamContacts) { contact in
                        NavigationLink {
                            ContactDetailView(contact: contact, ownerOrgId: ownerOrgId) {
                                Task { await loadContacts() }
                                onChanged?()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                contactAvatar(contact)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(contact.name)
                                        .font(.subheadline.weight(.medium))
                                    if let role = contact.contactRole, !role.isEmpty {
                                        Text(role)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)

                        if contact.id != teamContacts.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func contactAvatar(_ contact: Obj) -> some View {
        let initials = contact.name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined()
        return Circle()
            .fill(Color.teal.opacity(0.12))
            .frame(width: 36, height: 36)
            .overlay {
                Text(initials.isEmpty ? "?" : initials)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.teal)
            }
    }

    // MARK: - Delete

    private var deleteSection: some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label("Delete \(isCompany ? "Company" : "Team")", systemImage: "trash")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color.red.opacity(0.08))
                .foregroundStyle(.red)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func editableBinding(_ keyPath: WritableKeyPath<Obj, String?>) -> Binding<String> {
        Binding(
            get: { team[keyPath: keyPath] ?? "" },
            set: { team[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    // MARK: - Data

    private func loadContacts() async {
        isLoading = true
        do {
            let all = try await Store.shared.contacts(orgId: ownerOrgId)
            teamContacts = all.filter { $0.contactCompanyName == team.name }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func saveChanges() async {
        team.updatedAt = .now
        do {
            try await Store.shared.update(team)
            isEditing = false
            onChanged?()
            await loadContacts()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func deleteTeam() async {
        do {
            try await Store.shared.delete(objectId: team.id)
            onChanged?()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
