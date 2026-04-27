import SwiftUI

struct ReconcileContactSheet: View {
    let contact: Obj
    var onLinked: ((UUID) -> Void)?

    @State private var searchText = ""
    @State private var results: [User] = []
    @State private var isSearching = false
    @State private var linkingId: UUID?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                OrgSearchBar(text: $searchText, placeholder: "Search by name or email…")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                if searchText.count < 2 {
                    promptView
                } else if isSearching {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if results.isEmpty {
                    noResultsView
                } else {
                    resultsList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Link to Fezer User")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task(id: searchText) {
                await performSearch()
            }
            .task {
                prefillSearch()
            }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
        }
    }

    private var promptView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.badge.key")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text("Link \(contact.name) to a Fezer account")
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
            Text("Type 2+ characters to search. Once linked, this contact will show their real profile.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noResultsView: some View {
        OrgEmptyState(
            icon: "magnifyingglass",
            title: "No matching users",
            message: "This person may not have a Fezer account yet."
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsList: some View {
        List {
            ForEach(results, id: \.id) { user in
                Button {
                    Task { await link(to: user) }
                } label: {
                    HStack(spacing: 12) {
                        AsyncImageView(url: user.fullAvatarUrl, size: 44, cornerRadius: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.displayName)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(user.email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if linkingId == user.id {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "link.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .disabled(linkingId != nil)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func prefillSearch() {
        if let email = contact.contactEmail, !email.isEmpty {
            searchText = email
        } else {
            searchText = contact.name
        }
    }

    private func performSearch() async {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else {
            results = []
            return
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == q else { return }
        isSearching = true
        results = await Store.shared.searchPeople(query: q, limit: 20)
        isSearching = false
    }

    private func link(to user: User) async {
        linkingId = user.id
        do {
            try await Store.shared.linkContactToUser(contact.id, userId: user.id)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onLinked?(user.id)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        linkingId = nil
    }
}
