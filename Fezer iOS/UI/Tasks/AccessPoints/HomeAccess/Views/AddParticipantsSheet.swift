import SwiftUI
import Contacts

struct AddParticipantsSheet: View {
    let task: TaskDetailed
    var assignMode: Bool = false
    var onAdded: () -> Void = {}
    var onAssigned: ((_ userId: UUID, _ displayName: String) -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selection: Set<SelectablePerson> = []
    @State private var scope: Scope = .fezer
    @State private var didCopy = false
    @StateObject private var vm = AddParticipantsViewModel()
    
    enum Scope: String, CaseIterable { case contacts = "Contacts", fezer = "Fezer" }
    
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                scopePicker
                Divider()
                content
            }
            copyInviteFloatingPill
                .padding(.trailing, 16)
                .padding(.bottom, 16)
        }
            .navigationTitle(assignMode ? "Assign To" : "Add Participants")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .task { await vm.bootstrap(taskId: task.id, assignMode: assignMode) }
        .alert("Couldn’t add participants", isPresented: Binding(
            get: { vm.lastError != nil },
            set: { if !$0 { vm.lastError = nil } }
        )) {
            Button("OK", role: .cancel) { vm.lastError = nil }
        } message: {
            Text(vm.lastError ?? "")
        }
        .onChange(of: scope) { _, newScope in
            Task { await vm.switchScope(to: newScope, query: query) }
        }
    }
    
    private var scopePicker: some View {
        Picker("Scope", selection: $scope) {
            ForEach(Scope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented).padding(16)
    }
    
    private var content: some View {
        VStack(spacing: 12) {
            searchBar
            resultsList
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemGroupedBackground))
    }

    private var copyInviteFloatingPill: some View {
        Button(action: {
            Task {
                await vm.copyInviteLink(taskId: task.id)
                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { didCopy = true }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { didCopy = false }
            }
        }) {
            HStack(spacing: 8) {
                Image(systemName: didCopy ? "checkmark" : "link")
                    .font(.system(size: 14, weight: .bold))
                Text(didCopy ? "Copied" : "Copy invite link")
                    .font(.system(size: 13, weight: .semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(didCopy ? Color.green : Color.blue)
            )
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Copy invite link")
    }
    
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.systemGray4), lineWidth: 0.5))
        .onChange(of: query) { _, newValue in Task { await vm.search(scope: scope, query: newValue) } }
    }
    
    private var resultsList: some View {
        Group {
            if vm.isSearching {
                ProgressView().tint(.blue)
            } else if !vm.results.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.results) { person in
                            AddPeopleSelectableRow(person: person, isSelected: selection.contains(person)) {
                                if assignMode {
                                    selection = selection.contains(person) ? [] : [person]
                                } else {
                                    if selection.contains(person) { selection.remove(person) } else { selection.insert(person) }
                                }
                            }
                        }
                    }
                }
            } else {
                EmptyView()
            }
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarLeading) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            Button(action: {
                Task {
                    if assignMode {
                        if let person = selection.first,
                           let result = await vm.assign(selected: person) {
                            onAssigned?(result.userId, result.displayName)
                            onAdded()
                            dismiss()
                        }
                    } else {
                        if await vm.add(selected: Array(selection)) {
                            onAdded()
                            dismiss()
                        }
                    }
                }
            }) {
                Text(assignMode
                     ? (selection.isEmpty ? "Assign" : "Assign")
                     : (selection.isEmpty ? "Add" : "Add (\(selection.count))"))
            }
            .disabled(selection.isEmpty)
        }
    }
    
    private var placeholder: String { scope == .contacts ? "Search contacts" : "Search Fezer users" }
}

struct AddPeopleSelectableRow: View {
    let person: SelectablePerson
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                AsyncImageView(url: person.avatarUrl, size: 40, cornerRadius: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.displayName).font(.subheadline).fontWeight(.medium)
                    if let sub = person.subtitle { Text(sub).font(.caption).foregroundColor(.secondary) }
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .green : .secondary)
            }
            .padding(12)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - ViewModel & Models

@MainActor
final class AddParticipantsViewModel: ObservableObject {
    @Published var isSearching = false
    @Published var lastError: String?
    @Published var results: [SelectablePerson] = []
    private var allFezerUsers: [SelectablePerson] = []
    private var allContacts: [SelectablePerson] = []
    private var existingParticipantUserIds: Set<UUID> = []
    
    private var currentTaskId: UUID?
    /// When set, `add` shares a **note** instead of a task.
    private var currentNoteId: UUID?
    
    private var isAssignMode = false

    func bootstrap(taskId: UUID, assignMode: Bool = false) async {
        currentTaskId = taskId
        currentNoteId = nil
        isAssignMode = assignMode
        await loadExistingParticipants(taskId: taskId)
        await loadFezerUsers()
        await switchScope(to: .fezer, query: "")
    }

    /// Load directory + contact search for **Share note** (same UX as “Add people” on a task).
    func bootstrapForNote(noteId: UUID) async {
        currentTaskId = nil
        currentNoteId = noteId
        isAssignMode = false
        await loadExistingNoteParticipants(noteId: noteId)
        await loadFezerUsers()
        await switchScope(to: .fezer, query: "")
    }

    /// Re-filter Fezer list after the shared-with list changes (e.g. after `shareNote`).
    func refreshNoteParticipantRoster(noteId: UUID) async {
        currentNoteId = noteId
        await loadExistingNoteParticipants(noteId: noteId)
        await loadFezerUsers()
        await switchScope(to: .fezer, query: "")
    }
    
    func switchScope(to scope: AddParticipantsSheet.Scope, query: String) async {
        switch scope {
        case .fezer:
            results = filtered(allFezerUsers, by: query)
        case .contacts:
            if allContacts.isEmpty {
                await requestContactsAccessAndLoad()
            }
            results = filtered(allContacts, by: query)
        }
    }
    
    func search(scope: AddParticipantsSheet.Scope, query: String) async {
        isSearching = true
        defer { isSearching = false }
        switch scope {
        case .fezer:
            results = filtered(allFezerUsers, by: query)
        case .contacts:
            results = filtered(allContacts, by: query)
        }
    }
    
    /// - Returns: `true` if every selected person was shared without error.
    @discardableResult
    func add(selected: [SelectablePerson], noteCanEdit: Bool? = nil) async -> Bool {
        guard let actorId = AuthManager.shared.currentUser?.id else { return false }
        if let noteId = currentNoteId, let canEdit = noteCanEdit {
            return await addNoteShares(selected: selected, noteId: noteId, canEdit: canEdit, actorId: actorId)
        }
        guard let taskId = currentTaskId else { return false }
        lastError = nil
        var firstError: String?
        for person in selected {
            if let userId = person.userId {
                do {
                    try await Store.shared.shareTask(taskId: taskId, with: userId, by: actorId)
                } catch {
                    if firstError == nil { firstError = error.localizedDescription }
                }
            } else if let email = person.email, !email.isEmpty {
                do {
                    if let user = try await Store.shared.lookupUserByEmail(email) {
                        try await Store.shared.shareTask(taskId: taskId, with: user.id, by: actorId)
                    }
                    // TODO(V2): Email invite when no Fezer user — token-based invites need migration
                } catch {
                    if firstError == nil { firstError = error.localizedDescription }
                }
            }
        }
        if let firstError {
            lastError = firstError
            return false
        }
        return true
    }

    private func addNoteShares(
        selected: [SelectablePerson],
        noteId: UUID,
        canEdit: Bool,
        actorId: UUID
    ) async -> Bool {
        lastError = nil
        var firstError: String?
        for person in selected {
            if let userId = person.userId {
                if userId == actorId { continue }
                do {
                    try await Store.shared.shareNote(
                        noteId: noteId, with: userId, by: actorId, canEdit: canEdit
                    )
                } catch {
                    if firstError == nil { firstError = error.localizedDescription }
                }
            } else if let email = person.email, !email.isEmpty {
                do {
                    if let user = try await Store.shared.lookupUserByEmail(email) {
                        guard user.id != actorId else { continue }
                        try await Store.shared.shareNote(
                            noteId: noteId, with: user.id, by: actorId, canEdit: canEdit
                        )
                    }
                } catch {
                    if firstError == nil { firstError = error.localizedDescription }
                }
            }
        }
        if let firstError {
            lastError = firstError
            return false
        }
        return true
    }
    
    struct AssignResult {
        let userId: UUID
        let displayName: String
    }

    func assign(selected person: SelectablePerson) async -> AssignResult? {
        if currentNoteId != nil { return nil }
        guard let taskId = currentTaskId,
              let actorId = AuthManager.shared.currentUser?.id else { return nil }
        lastError = nil

        var targetUserId: UUID?
        if let userId = person.userId {
            targetUserId = userId
        } else if let email = person.email, !email.isEmpty {
            if let user = try? await Store.shared.lookupUserByEmail(email) {
                targetUserId = user.id
            }
        }
        guard let userId = targetUserId else {
            lastError = "Could not find a Fezer account for this person."
            return nil
        }
        do {
            try await Store.shared.assignTask(taskId, to: userId, by: actorId)
            let resolvedName = (try? await Store.shared.lookupUser(userId))?.displayName
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let displayName = (resolvedName?.isEmpty == false) ? resolvedName! : person.displayName
            return AssignResult(userId: userId, displayName: displayName)
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func copyInviteLink(taskId: UUID) async {
        // TODO(V2): Token-based invite links — this copies a task URL placeholder until invite tokens are migrated
        let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
        if let url = URL(string: base)?.appendingPathComponent("task").appendingPathComponent(taskId.uuidString) {
            UIPasteboard.general.string = url.absoluteString
        }
    }

    func copyNoteInviteLink(noteId: UUID) async {
        let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
        if let url = URL(string: base)?.appendingPathComponent("note").appendingPathComponent(noteId.uuidString) {
            UIPasteboard.general.string = url.absoluteString
        }
    }
    
    private func filtered(_ list: [SelectablePerson], by query: String) -> [SelectablePerson] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return list }
        let lower = q.lowercased()
        return list.filter { person in
            person.displayName.lowercased().contains(lower) ||
            (person.email?.lowercased().contains(lower) ?? false) ||
            (person.subtitle?.lowercased().contains(lower) ?? false)
        }
    }
    
    private func loadFezerUsers() async {
        do {
            let users = try await UserManagementService.shared.fetchAllUsers()
            let candidates = users.filter { user in
                !existingParticipantUserIds.contains(user.id)
            }
            allFezerUsers = candidates.map { user in
                SelectablePerson(
                    id: user.id,
                    displayName: user.displayName,
                    subtitle: user.email,
                    userId: user.id,
                    email: user.email,
                    avatarUrl: user.fullAvatarUrl
                )
            }
        } catch {
            allFezerUsers = []
        }
    }

    private func loadExistingParticipants(taskId: UUID) async {
        do {
            let edges = try await Store.shared.taskCollaborators(taskId: taskId)
            existingParticipantUserIds = Set(edges.map(\.subjectId))
        } catch {
            existingParticipantUserIds = []
        }
    }

    private func loadExistingNoteParticipants(noteId: UUID) async {
        do {
            let edges = try await Store.shared.noteCollaborators(noteId: noteId)
            var ids = Set(edges.map(\.subjectId))
            let note = try await Store.shared.object(id: noteId)
            if let ownerId = note?.createdBy {
                ids.insert(ownerId)
            }
            if let currentUserId = AuthManager.shared.currentUser?.id {
                ids.insert(currentUserId)
            }
            existingParticipantUserIds = ids
        } catch {
            existingParticipantUserIds = Set([AuthManager.shared.currentUser?.id].compactMap { $0 })
        }
    }
    
    private func requestContactsAccessAndLoad() async {
        let store = CNContactStore()
        do {
            let status = CNContactStore.authorizationStatus(for: .contacts)
            if status == .notDetermined {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    store.requestAccess(for: .contacts) { granted, error in
                        if let error = error { continuation.resume(throwing: error); return }
                        continuation.resume()
                    }
                }
            }
            guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else {
                allContacts = []
                return
            }
            let keys: [CNKeyDescriptor] = [CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor, CNContactEmailAddressesKey as CNKeyDescriptor, CNContactPhoneNumbersKey as CNKeyDescriptor]
            let request = CNContactFetchRequest(keysToFetch: keys)
            var items: [SelectablePerson] = []
            try store.enumerateContacts(with: request) { contact, _ in
                let name = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
                if let emailVal = contact.emailAddresses.first?.value as String? {
                    items.append(SelectablePerson(id: UUID(), displayName: name.isEmpty ? emailVal : name, subtitle: emailVal, userId: nil, email: emailVal, avatarUrl: nil))
                } else if let phoneVal = contact.phoneNumbers.first?.value.stringValue {
                    items.append(SelectablePerson(id: UUID(), displayName: name.isEmpty ? phoneVal : name, subtitle: phoneVal, userId: nil, email: nil, avatarUrl: nil))
                }
            }
            allContacts = items
        } catch {
            allContacts = []
        }
    }
}

struct SelectablePerson: Identifiable, Hashable {
    let id: UUID
    let displayName: String
    let subtitle: String?
    let userId: UUID?
    let email: String?
    let avatarUrl: String?
}


