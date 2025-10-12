import SwiftUI

struct AddParticipantsSheet: View {
    let task: TaskDetailed
    var onAdded: () -> Void = {}
    
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selection: Set<SelectablePerson> = []
    @State private var scope: Scope = .fezer
    @State private var isInvitingDirect = false
    @State private var directTarget = ""
    @StateObject private var vm = AddParticipantsViewModel()
    
    enum Scope: String, CaseIterable { case contacts = "Contacts", fezer = "Fezer", invite = "Invite" }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                scopePicker
                Divider()
                content
            }
            .navigationTitle("Add Participants")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .task { await vm.bootstrap(taskId: task.id) }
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
            if scope == .invite { directInvite }
            resultsList
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemGroupedBackground))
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
    
    private var directInvite: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Invite by email or phone")
                .font(.subheadline)
                .fontWeight(.medium)
            HStack(spacing: 8) {
                TextField("name@example.com or +1 555-1234", text: $directTarget)
                    .textFieldStyle(.roundedBorder)
                Button(action: { Task { await vm.invite(target: directTarget, role: .editor); directTarget = ""; onAdded(); dismiss() } }) {
                    Label("Send", systemImage: "paperplane.fill")
                }
                .disabled(directTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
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
    
    private var placeholder: String { scope == .contacts ? "Search contacts" : (scope == .fezer ? "Search Fezer users" : "Enter email or phone") }
}

private struct SelectableRow: View {
    let person: SelectablePerson
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 40, height: 40)
                    .overlay(Text(String(person.displayName.prefix(1))).font(.system(size: 16, weight: .semibold)).foregroundColor(.blue))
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

// MARK: - ViewModel & Models (UI-only placeholders)

@MainActor
final class AddParticipantsViewModel: ObservableObject {
    @Published var isSearching = false
    @Published var results: [SelectablePerson] = []
    
    private var currentTaskId: UUID?
    
    func bootstrap(taskId: UUID) async {
        currentTaskId = taskId
    }
    
    func search(scope: AddParticipantsSheet.Scope, query: String) async {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { results = []; return }
        isSearching = true
        // TODO: Integrate contacts search and Fezer user search
        await Task.sleep(200_000_000)
        results = demoResults(matching: query)
        isSearching = false
    }
    
    func add(selected: [SelectablePerson]) async {
        // TODO: Integrate API to add selected users
    }
    
    func invite(target: String, role: TaskParticipant.Role) async {
        // TODO: Integrate API to create invite and send
    }
    
    private func demoResults(matching query: String) -> [SelectablePerson] {
        [
            SelectablePerson(id: UUID(), displayName: "Alex Johnson", subtitle: "alex@fezer.app"),
            SelectablePerson(id: UUID(), displayName: "Sam Carter", subtitle: "+1 555-0101"),
        ].filter { $0.displayName.lowercased().contains(query.lowercased()) || ($0.subtitle ?? "").lowercased().contains(query.lowercased()) }
    }
}

struct SelectablePerson: Identifiable, Hashable {
    let id: UUID
    let displayName: String
    let subtitle: String?
}


