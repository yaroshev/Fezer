import SwiftUI
import Contacts

struct AddParticipantsSheet: View {
    let task: TaskDetailed
    var onAdded: () -> Void = {}
    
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
            .navigationTitle("Add Participants")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .task { await vm.bootstrap(taskId: task.id) }
        .onChange(of: scope) { newScope in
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
        .onChange(of: query) { newValue in Task { await vm.search(scope: scope, query: newValue) } }
    }
    
    private var resultsList: some View {
        Group {
            if vm.isSearching {
                ProgressView().tint(.blue)
            } else if !vm.results.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.results) { person in
                            SelectableRow(person: person, isSelected: selection.contains(person)) {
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
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarLeading) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            Button(action: { Task { await vm.add(selected: Array(selection)); onAdded(); dismiss() } }) {
                Text(selection.isEmpty ? "Add" : "Add (\(selection.count))")
            }
            .disabled(selection.isEmpty)
        }
    }
    
    private var placeholder: String { scope == .contacts ? "Search contacts" : "Search Fezer users" }
}

private struct SelectableRow: View {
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
    @Published var results: [SelectablePerson] = []
    private var allFezerUsers: [SelectablePerson] = []
    private var allContacts: [SelectablePerson] = []
    private var existingParticipantUserIds: Set<UUID> = []
    
    private var currentTaskId: UUID?
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    
    func bootstrap(taskId: UUID) async {
        currentTaskId = taskId
        await loadExistingParticipants(taskId: taskId)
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
    
    func add(selected: [SelectablePerson]) async {
        guard let taskId = currentTaskId else { return }
        let iso = ISO8601DateFormatter()
        for person in selected {
            if let userId = person.userId {
                let insert = TaskCollaboratorInsert(
                    id: UUID().uuidString,
                    task_id: taskId.uuidString,
                    user_id: userId.uuidString,
                    created_at: iso.string(from: Date())
                )
                do {
                    let _ = try await supabase
                        .from("task_collaborators")
                        .insert(insert)
                        .execute()
                } catch {
                    // ignore errors (e.g., duplicate)
                }
            } else if let email = person.email, !email.isEmpty {
                do { let _ = try await TaskShareService.shared.createInvite(taskId: taskId, inviteeEmail: email) } catch {}
            }
        }
    }
    
    func copyInviteLink(taskId: UUID) async {
        do {
            let invite = try await TaskShareService.shared.createInvite(taskId: taskId)
            let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
            if let url = URL(string: base)?.appendingPathComponent("invite").appendingPathComponent(invite.token) {
                UIPasteboard.general.string = url.absoluteString
            }
        } catch {
            // no-op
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

    private struct TaskCollaboratorUserIdRow: Decodable {
        let user_id: String?
    }

    private func loadExistingParticipants(taskId: UUID) async {
        do {
            let response = try await supabase
                .from("task_collaborators")
            
                .select("user_id")
                .eq("task_id", value: taskId.uuidString)
                .execute()
            if let rows = try? JSONDecoder().decode([TaskCollaboratorUserIdRow].self, from: response.data) {
                let ids = rows.compactMap { row in row.user_id.flatMap { UUID(uuidString: $0) } }
                existingParticipantUserIds = Set(ids)
            } else {
                existingParticipantUserIds = []
            }
        } catch {
            existingParticipantUserIds = []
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


