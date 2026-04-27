import SwiftUI

struct ContactDetailView: View {
    @State var contact: Obj
    let ownerOrgId: UUID
    var onChanged: (() -> Void)?

    @State private var projectEdges: [Edge] = []
    @State private var projects: [Obj] = []
    @State private var linkedUser: User?
    @State private var isLoadingProjects = true
    @State private var isEditing = false
    @State private var showArchiveConfirm = false
    @State private var showDeletePermanentlyConfirm = false
    @State private var showAssignProject = false
    @State private var showReconcile = false
    @State private var showInviteSheet = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headerCard
                actionsRow
                if contact.linkedUserId != nil {
                    linkedUserSection
                }
                projectsSection
                notesSection
                if !isEditing {
                    if contact.isArchived {
                        deleteArchivedSection
                    } else {
                        archiveSection
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(contact.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if isEditing {
                    Button("Done") {
                        Task { await saveChanges() }
                    }
                    .fontWeight(.semibold)
                } else {
                    Menu {
                        Button { isEditing = true } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        Divider()
                        if contact.linkedUserId == nil {
                            Button { showInviteSheet = true } label: {
                                Label("Invite to Fezer", systemImage: "envelope.badge.plus")
                            }
                            Button { showReconcile = true } label: {
                                Label("Link Existing User", systemImage: "person.badge.key")
                            }
                        } else {
                            Button { unlinkUser() } label: {
                                Label("Unlink User", systemImage: "person.badge.minus")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .task { await loadData() }
        .refreshable { await loadData() }
        .sheet(isPresented: $showAssignProject) {
            AssignContactToProjectSheet(contact: contact, orgId: ownerOrgId) {
                Task { await loadProjectAssignments() }
            }
        }
        .sheet(isPresented: $showReconcile) {
            ReconcileContactSheet(contact: contact) { userId in
                Task {
                    try? await Store.shared.linkContactToUser(contact.id, userId: userId)
                    contact.linkedUserId = userId
                    linkedUser = try? await Store.shared.lookupUser(userId)
                    onChanged?()
                }
            }
        }
        .sheet(isPresented: $showInviteSheet) {
            InviteContactSheet(contact: contact, orgId: ownerOrgId) { userId in
                Task {
                    try? await Store.shared.linkContactToUser(contact.id, userId: userId)
                    contact.linkedUserId = userId
                    linkedUser = try? await Store.shared.lookupUser(userId)
                    onChanged?()
                }
            }
        }
        .confirmationDialog("Archive Contact?", isPresented: $showArchiveConfirm, titleVisibility: .visible) {
            Button("Archive", role: .destructive) {
                Task { await archiveContact() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove \(contact.name) from all projects. You can view archived contacts later.")
        }
        .confirmationDialog("Delete contact permanently?", isPresented: $showDeletePermanentlyConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await deleteContactPermanently() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(contact.name) from the organization. This cannot be undone.")
        }
        .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            if let error { Text(error) }
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                contactAvatar
                VStack(alignment: .leading, spacing: 4) {
                    if isEditing {
                        TextField("Name", text: $contact.name)
                            .font(.title3.weight(.semibold))
                    } else {
                        HStack(spacing: 6) {
                            Text(contact.name)
                                .font(.title3.weight(.semibold))
                            if contact.linkedUserId != nil {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }
                        }
                    }

                    if isEditing {
                        TextField("Role / Title", text: editableBinding(\.contactRole))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if let role = contact.contactRole, !role.isEmpty {
                        Text(role)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if !isEditing && contact.isClientContact {
                        Label("Client", systemImage: "person.text.rectangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.teal)
                    }

                    if let companyName = contact.contactCompanyName, !companyName.isEmpty {
                        Label(companyName, systemImage: "building.2")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isEditing {
                VStack(spacing: 10) {
                    editField(icon: "phone", placeholder: "Phone", binding: editableBinding(\.contactPhone))
                    editField(icon: "envelope", placeholder: "Email", binding: editableBinding(\.contactEmail))
                    editField(icon: "building.2", placeholder: "Company name", binding: editableBinding(\.contactCompanyName))
                    Toggle(isOn: Binding(
                        get: { contact.isClientContact },
                        set: { contact.isClientContact = $0 }
                    )) {
                        Text("Client contact")
                            .font(.subheadline)
                    }
                    .tint(.teal)
                }
            } else {
                contactInfoRows
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var contactAvatar: some View {
        let initials = contact.name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined()

        return Circle()
            .fill(avatarColor.opacity(0.15))
            .frame(width: 56, height: 56)
            .overlay {
                Text(initials.isEmpty ? "?" : initials)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(avatarColor)
            }
    }

    private var avatarColor: Color {
        let seed = contact.contactCompanyName ?? contact.name
        let colors: [Color] = [.blue, .purple, .orange, .teal, .pink, .indigo, .mint, .cyan]
        return colors[abs(seed.hashValue) % colors.count]
    }

    @ViewBuilder
    private var contactInfoRows: some View {
        let items: [(icon: String, value: String, action: (() -> Void)?)] = [
            ("phone.fill", contact.contactPhone ?? "", contact.contactPhone.flatMap { p in
                { callPhone(p) }
            }),
            ("envelope.fill", contact.contactEmail ?? "", contact.contactEmail.flatMap { e in
                { emailContact(e) }
            }),
        ].filter { !$0.value.isEmpty }

        if !items.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    if let action = item.action {
                        Button(action: action) {
                            infoRow(icon: item.icon, value: item.value, tappable: true)
                        }
                        .buttonStyle(.plain)
                    } else {
                        infoRow(icon: item.icon, value: item.value, tappable: false)
                    }

                    if idx < items.count - 1 {
                        Divider().padding(.leading, 36)
                    }
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func infoRow(icon: String, value: String, tappable: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(tappable ? .blue : .primary)
            Spacer()
        }
        .padding(.vertical, 6)
    }

    // MARK: - Actions

    private var actionsRow: some View {
        HStack(spacing: 10) {
            if let phone = contact.contactPhone, !phone.isEmpty {
                actionButton(icon: "phone.fill", label: "Call", color: .green) {
                    callPhone(phone)
                }
            }
            if let email = contact.contactEmail, !email.isEmpty {
                actionButton(icon: "envelope.fill", label: "Email", color: .blue) {
                    emailContact(email)
                }
            }
            actionButton(icon: "hammer.fill", label: "Project", color: .orange) {
                showAssignProject = true
            }
            if contact.linkedUserId == nil {
                actionButton(icon: "person.badge.plus", label: "Invite", color: .purple) {
                    showInviteSheet = true
                }
            }
        }
    }

    private func actionButton(icon: String, label: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.body)
                Text(label)
                    .font(.caption2.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(color.opacity(0.1))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Linked User

    @ViewBuilder
    private var linkedUserSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            OrgSectionHeader(title: "Linked Fezer Account")

            if let user = linkedUser {
                HStack(spacing: 12) {
                    AsyncImageView(url: user.fullAvatarUrl, size: 40, cornerRadius: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.displayName)
                            .font(.subheadline.weight(.medium))
                        Text(user.email)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
        }
    }

    // MARK: - Projects

    private var projectsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            OrgSectionHeader(title: "Projects", count: projects.count) {
                showAssignProject = true
            }

            if isLoadingProjects {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .padding(.vertical, 24)
            } else if projects.isEmpty {
                OrgEmptyState(
                    icon: "hammer",
                    title: "No projects",
                    message: "Assign this contact to a project",
                    action: { showAssignProject = true },
                    actionLabel: "Assign"
                )
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(projects) { project in
                        HStack(spacing: 12) {
                            Image(systemName: "hammer.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .frame(width: 24)
                            Text(project.name)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Button {
                                Task { await removeFromProject(project.id) }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 8)

                        if project.id != projects.last?.id {
                            Divider().padding(.leading, 36)
                        }
                    }
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - Notes

    @ViewBuilder
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            OrgSectionHeader(title: "Notes")

            if isEditing {
                TextEditor(text: editableBinding(\.notes))
                    .font(.subheadline)
                    .frame(minHeight: 80)
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                let text = contact.notes ?? ""
                Text(text.isEmpty ? "No notes" : text)
                    .font(.subheadline)
                    .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - Archive

    private var archiveSection: some View {
        Button(role: .destructive) {
            showArchiveConfirm = true
        } label: {
            Label("Archive Contact", systemImage: "archivebox")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color.red.opacity(0.08))
                .foregroundStyle(.red)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var deleteArchivedSection: some View {
        Button(role: .destructive) {
            showDeletePermanentlyConfirm = true
        } label: {
            Label("Delete Permanently", systemImage: "trash")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color.red.opacity(0.08))
                .foregroundStyle(.red)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Edit Helpers

    private func editableBinding(_ keyPath: WritableKeyPath<Obj, String?>) -> Binding<String> {
        Binding(
            get: { contact[keyPath: keyPath] ?? "" },
            set: { contact[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    private func editField(icon: String, placeholder: String, binding: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            TextField(placeholder, text: binding)
                .font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Actions

    private func callPhone(_ number: String) {
        let cleaned = number.replacingOccurrences(of: "[^0-9+]", with: "", options: .regularExpression)
        guard let url = URL(string: "tel://\(cleaned)") else { return }
        UIApplication.shared.open(url)
    }

    private func emailContact(_ email: String) {
        guard let url = URL(string: "mailto:\(email)") else { return }
        UIApplication.shared.open(url)
    }

    private func unlinkUser() {
        Task {
            contact.linkedUserId = nil
            contact.updatedAt = .now
            try? await Store.shared.update(contact)
            linkedUser = nil
            onChanged?()
        }
    }

    // MARK: - Data

    private func loadData() async {
        async let p: () = loadProjectAssignments()
        async let u: () = loadLinkedUser()
        async let r: () = autoReconcile()
        _ = await (p, u, r)
    }

    /// If the contact has an email but no linked user, check if a Fezer user exists with that email and auto-link.
    private func autoReconcile() async {
        guard contact.linkedUserId == nil,
              let email = contact.contactEmail, !email.isEmpty else { return }
        guard let user = try? await Store.shared.lookupUserByEmail(email) else { return }
        try? await Store.shared.linkContactToUser(contact.id, userId: user.id)
        await MainActor.run {
            contact.linkedUserId = user.id
            linkedUser = user
            onChanged?()
        }
    }

    private func loadProjectAssignments() async {
        isLoadingProjects = true
        do {
            projectEdges = try await Store.shared.edges(subjectId: contact.id, predicate: .assignedToProject, activeOnly: true)
            var loaded: [Obj] = []
            for edge in projectEdges {
                if let proj = try await Store.shared.object(id: edge.targetId) {
                    loaded.append(proj)
                }
            }
            projects = loaded
        } catch {
            self.error = error.localizedDescription
        }
        isLoadingProjects = false
    }

    private func loadLinkedUser() async {
        guard let userId = contact.linkedUserId else { return }
        linkedUser = try? await Store.shared.lookupUser(userId)
    }

    private func saveChanges() async {
        contact.updatedAt = .now
        do {
            try await Store.shared.update(contact)
            isEditing = false
            onChanged?()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func removeFromProject(_ projectId: UUID) async {
        do {
            try await Store.shared.removeContactFromProject(contact.id, projectId: projectId)
            projects.removeAll { $0.id == projectId }
            projectEdges.removeAll { $0.targetId == projectId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func archiveContact() async {
        do {
            try await Store.shared.archiveContact(contact.id)
            onChanged?()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func deleteContactPermanently() async {
        do {
            try await Store.shared.delete(objectId: contact.id)
            onChanged?()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
