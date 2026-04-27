import SwiftUI

/// Share a synced note: same “add people” experience as tasks (Fezer directory + contacts + link).
struct NoteShareSheet: View {
    let noteId: UUID
    let currentUserId: UUID

    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = AddParticipantsViewModel()
    @State private var query = ""
    @State private var scope: AddParticipantsSheet.Scope = .fezer
    @State private var selection: Set<SelectablePerson> = []
    @State private var didCopy = false
    @State private var sharePermission: NoteSharePermission = .view
    @State private var collaborators: [NoteCollaboratorRow] = []
    @State private var isLoadingRoster = false
    @State private var isAdding = false
    @State private var errorText: String?

    enum NoteSharePermission: String, CaseIterable {
        case view = "View"
        case edit = "Edit"
        var canEdit: Bool { self == .edit }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    accessPicker
                    scopePicker
                    Divider()
                    addPeopleContent
                    if !collaborators.isEmpty {
                        sharedWithSection
                    }
                }
                copyNoteLinkPill
                    .padding(.trailing, 16)
                    .padding(.bottom, 16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Share note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .task {
                await vm.bootstrapForNote(noteId: noteId)
                await loadCollaborators()
            }
            .onChange(of: scope) { _, newScope in
                Task { await vm.switchScope(to: newScope, query: query) }
            }
            .alert("Couldn’t share", isPresented: Binding(
                get: { errorText != nil || vm.lastError != nil },
                set: { if !$0 { errorText = nil; vm.lastError = nil } }
            )) {
                Button("OK", role: .cancel) { errorText = nil; vm.lastError = nil }
            } message: {
                Text(errorText ?? vm.lastError ?? "")
            }
        }
    }

    private var accessPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Access for new people")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 12)
            Picker("Access", selection: $sharePermission) {
                Text(NoteSharePermission.view.rawValue).tag(NoteSharePermission.view)
                Text(NoteSharePermission.edit.rawValue).tag(NoteSharePermission.edit)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private var scopePicker: some View {
        Picker("Scope", selection: $scope) {
            ForEach(AddParticipantsSheet.Scope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(16)
    }

    private var addPeopleContent: some View {
        VStack(spacing: 12) {
            searchBar
            resultsList
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.systemGray4), lineWidth: 0.5))
        .onChange(of: query) { _, newValue in
            Task { await vm.search(scope: scope, query: newValue) }
        }
    }

    private var placeholder: String { scope == .contacts ? "Search contacts" : "Search Fezer users" }

    private var resultsList: some View {
        Group {
            if vm.isSearching {
                ProgressView()
                    .tint(.blue)
            } else if !vm.results.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.results) { person in
                            AddPeopleSelectableRow(person: person, isSelected: selection.contains(person)) {
                                if selection.contains(person) { selection.remove(person) } else { selection.insert(person) }
                            }
                        }
                    }
                }
            } else {
                EmptyView()
            }
        }
    }

    private var sharedWithSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Shared with")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
            VStack(spacing: 0) {
                ForEach(Array(collaborators.enumerated()), id: \.element.id) { idx, row in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.displayName)
                                .font(.subheadline.weight(.semibold))
                            Text(row.email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker(
                            "Permission",
                            selection: Binding(
                                get: { row.canEdit ? NoteSharePermission.edit : NoteSharePermission.view },
                                set: { new in
                                    Task { await setPermission(row: row, canEdit: new.canEdit) }
                                }
                            )
                        ) {
                            Text("View").tag(NoteSharePermission.view)
                            Text("Edit").tag(NoteSharePermission.edit)
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        Button(role: .destructive) {
                            Task { await remove(row: row) }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                    }
                    .padding(12)
                    .background(Color(.systemBackground))
                    if idx < collaborators.count - 1 {
                        Divider()
                            .padding(.leading, 12)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
        }
        .padding(.top, 8)
        .padding(.bottom, 88)
        .overlay { if isLoadingRoster { ProgressView() } }
    }

    private var copyNoteLinkPill: some View {
        Button {
            Task {
                await vm.copyNoteInviteLink(noteId: noteId)
                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { didCopy = true }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { didCopy = false }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: didCopy ? "checkmark" : "link")
                    .font(.system(size: 14, weight: .bold))
                Text(didCopy ? "Copied" : "Copy note link")
                    .font(.system(size: 13, weight: .semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Capsule().fill(didCopy ? Color.green : Color.blue))
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Copy note link")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button("Done") { dismiss() }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                Task { await addSelected() }
            } label: {
                Text(selection.isEmpty ? "Add" : "Add (\(selection.count))")
            }
            .disabled(selection.isEmpty || isAdding)
        }
    }

    private func addSelected() async {
        isAdding = true
        defer { isAdding = false }
        let canEdit = sharePermission.canEdit
        let ok = await vm.add(selected: Array(selection), noteCanEdit: canEdit)
        if ok {
            selection.removeAll()
            await loadCollaborators()
            await vm.refreshNoteParticipantRoster(noteId: noteId)
        }
    }

    private func loadCollaborators() async {
        isLoadingRoster = true
        defer { isLoadingRoster = false }
        do {
            let edges = try await Store.shared.noteCollaborators(noteId: noteId)
            var rows: [NoteCollaboratorRow] = []
            for e in edges {
                let u = try? await Store.shared.lookupUser(e.subjectId)
                rows.append(NoteCollaboratorRow(
                    edgeId: e.id,
                    userId: e.subjectId,
                    displayName: u?.displayName ?? e.subjectId.uuidString,
                    email: u?.email ?? "—",
                    canEdit: e.collaboratorCanEdit
                ))
            }
            await MainActor.run { collaborators = rows }
        } catch {
            await MainActor.run { errorText = error.localizedDescription }
        }
    }

    private func setPermission(row: NoteCollaboratorRow, canEdit: Bool) async {
        do {
            try await Store.shared.updateNoteCollaboratorPermission(edgeId: row.edgeId, canEdit: canEdit, by: currentUserId)
            await loadCollaborators()
        } catch {
            await MainActor.run { errorText = error.localizedDescription }
        }
    }

    private func remove(row: NoteCollaboratorRow) async {
        do {
            try await Store.shared.removeNoteCollaborator(edgeId: row.edgeId, by: currentUserId)
            await loadCollaborators()
            await vm.refreshNoteParticipantRoster(noteId: noteId)
        } catch {
            await MainActor.run { errorText = error.localizedDescription }
        }
    }
}

private struct NoteCollaboratorRow: Identifiable {
    var id: UUID { edgeId }
    let edgeId: UUID
    let userId: UUID
    let displayName: String
    let email: String
    let canEdit: Bool
}
