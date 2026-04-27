import SwiftUI

enum NoteCollaboratorsPresentation {
    case sheet
    case popover
}

/// Compact roster shown when tapping the person icon on a shared note.
/// Shows who's on the note, their permissions, and a quick "Add people" entry point.
struct NoteCollaboratorsSheet: View {
    let noteId: UUID
    let currentUserId: UUID
    /// When true the current user owns the note and can change permissions / remove people.
    let isOwner: Bool
    /// How the roster is shown (full sheet vs anchored popover by the people control).
    var presentation: NoteCollaboratorsPresentation = .sheet
    /// Opens the full NoteShareSheet to add new collaborators.
    var onAddPeople: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var owner: CollaboratorInfo?
    @State private var collaborators: [CollaboratorInfo] = []
    @State private var isLoading = true
    @State private var errorText: String?

    var body: some View {
        Group {
            switch presentation {
            case .sheet:
                NavigationStack { sheetContent }
            case .popover:
                popoverChrome
            }
        }
        .task { await loadRoster() }
        .alert("Error", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
    }

    private var sheetContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                headerSection
                rosterBody(bottomPadding: 32)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("People")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") { dismiss() }
            }
        }
    }

    private var popoverChrome: some View {
        VStack(alignment: .leading, spacing: 0) {
            popoverHeader
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    rosterBody(bottomPadding: 10)
                }
            }
            .frame(maxHeight: 360)
        }
        .frame(minWidth: 300, idealWidth: 328, maxWidth: 380)
    }

    @ViewBuilder
    private var popoverHeader: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("People")
                    .font(.headline.weight(.semibold))
                if isLoading {
                    Text("Loading…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    let total = (owner != nil ? 1 : 0) + collaborators.count
                    Text("\(total) \(total == 1 ? "person" : "people") on this note")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func rosterBody(bottomPadding: CGFloat) -> some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: presentation == .popover ? 88 : 100)
            } else {
                ownerRow
                if !collaborators.isEmpty {
                    collaboratorsList
                }
                if isOwner {
                    addPeopleButton
                }
            }
        }
        .padding(.bottom, bottomPadding)
    }

    // MARK: - Sections

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            let total = (owner != nil ? 1 : 0) + collaborators.count
            Text("\(total) \(total == 1 ? "person" : "people") on this note")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var ownerRow: some View {
        if let owner {
            VStack(alignment: .leading, spacing: 0) {
                Text("Owner")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                personCard(
                    name: owner.displayName,
                    email: owner.email,
                    avatarUrl: owner.avatarUrl,
                    permission: "Owner",
                    accentColor: .blue,
                    isCurrentUser: owner.isCurrentUser
                )
            }
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private var collaboratorsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Shared with")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
            VStack(spacing: 0) {
                ForEach(Array(collaborators.enumerated()), id: \.element.id) { idx, person in
                    collaboratorRow(person)
                    if idx < collaborators.count - 1 {
                        Divider().padding(.leading, 68)
                    }
                }
            }
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 16)
    }

    private func collaboratorRow(_ person: CollaboratorInfo) -> some View {
        HStack(alignment: .center, spacing: 12) {
            avatarView(avatarUrl: person.avatarUrl, displayName: person.displayName, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(nameLineText(displayName: person.displayName, isCurrentUser: person.isCurrentUser))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !person.email.isEmpty {
                    Text(person.email)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isOwner {
                Menu {
                    Button {
                        Task { await setPermission(person: person, canEdit: true) }
                    } label: {
                        Label("Can edit", systemImage: person.canEdit ? "checkmark" : "")
                    }
                    Button {
                        Task { await setPermission(person: person, canEdit: false) }
                    } label: {
                        Label("View only", systemImage: !person.canEdit ? "checkmark" : "")
                    }
                    Divider()
                    Button(role: .destructive) {
                        Task { await removePerson(person) }
                    } label: {
                        Label("Remove", systemImage: "xmark.circle")
                    }
                } label: {
                    permissionBadge(canEdit: person.canEdit)
                }
                .layoutPriority(1)
            } else {
                permissionBadge(canEdit: person.canEdit)
                    .layoutPriority(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var addPeopleButton: some View {
        Button {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                onAddPeople()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.accentColor)
                Text("Add people")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }

    // MARK: - Shared components

    private func nameLineText(displayName: String, isCurrentUser: Bool) -> String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if isCurrentUser, !trimmed.isEmpty {
            return "\(trimmed) (You)"
        }
        return trimmed.isEmpty ? "—" : trimmed
    }

    private func avatarView(avatarUrl: String?, displayName: String, size: CGFloat) -> some View {
        AsyncImageView(
            url: avatarUrl,
            size: size,
            cornerRadius: size / 2,
            initials: AvatarInitials.fromDisplayName(displayName),
            initialsTextColor: .white,
            initialsFill: AnyShapeStyle(Color.accentColor.opacity(0.9))
        )
        .overlay(
            Circle()
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private func personCard(
        name: String,
        email: String,
        avatarUrl: String?,
        permission: String,
        accentColor: Color,
        isCurrentUser: Bool
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            avatarView(avatarUrl: avatarUrl, displayName: name, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(nameLineText(displayName: name, isCurrentUser: isCurrentUser))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !email.isEmpty {
                    Text(email)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(permission)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accentColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(accentColor.opacity(0.12))
                )
                .layoutPriority(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 12)
    }

    private func permissionBadge(canEdit: Bool) -> some View {
        Text(canEdit ? "Edit" : "View")
            .font(.caption.weight(.semibold))
            .foregroundStyle(canEdit ? .orange : .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(canEdit ? Color.orange.opacity(0.12) : Color(.systemGray5))
            )
    }

    // MARK: - Data

    private func loadRoster() async {
        isLoading = true
        defer { isLoading = false }
        do {
            // Load note to find owner
            let note = try await Store.shared.object(id: noteId)
            if let creatorId = note?.createdBy {
                let u = try? await Store.shared.lookupUser(creatorId)
                owner = CollaboratorInfo(
                    id: creatorId,
                    edgeId: nil,
                    displayName: u?.displayName ?? "Owner",
                    email: u?.email ?? "",
                    avatarUrl: u?.fullAvatarUrl,
                    canEdit: true,
                    isCurrentUser: creatorId == currentUserId
                )
            }

            // Load collaborators
            let edges = try await Store.shared.noteCollaborators(noteId: noteId)
            var rows: [CollaboratorInfo] = []
            for e in edges {
                let u = try? await Store.shared.lookupUser(e.subjectId)
                rows.append(CollaboratorInfo(
                    id: e.subjectId,
                    edgeId: e.id,
                    displayName: u?.displayName ?? e.subjectId.uuidString,
                    email: u?.email ?? "",
                    avatarUrl: u?.fullAvatarUrl,
                    canEdit: e.collaboratorCanEdit,
                    isCurrentUser: e.subjectId == currentUserId
                ))
            }
            collaborators = rows
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func setPermission(person: CollaboratorInfo, canEdit: Bool) async {
        guard let edgeId = person.edgeId else { return }
        do {
            try await Store.shared.updateNoteCollaboratorPermission(edgeId: edgeId, canEdit: canEdit, by: currentUserId)
            await loadRoster()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func removePerson(_ person: CollaboratorInfo) async {
        guard let edgeId = person.edgeId else { return }
        do {
            try await Store.shared.removeNoteCollaborator(edgeId: edgeId, by: currentUserId)
            await loadRoster()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct CollaboratorInfo: Identifiable {
    let id: UUID
    let edgeId: UUID?
    let displayName: String
    let email: String
    let avatarUrl: String?
    let canEdit: Bool
    let isCurrentUser: Bool
}
