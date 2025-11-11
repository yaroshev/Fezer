import SwiftUI

struct PeoplePickerSheet: View {
	var onDone: (_ selected: [User]) -> Void

	@Environment(\.dismiss) private var dismiss
	@State private var users: [User] = []
	@State private var selected: Set<UUID> = []
	@State private var search: String = ""
	@State private var isLoading = false

	var body: some View {
		NavigationView {
			List {
				Section {
					HStack { Image(systemName: "magnifyingglass").foregroundColor(.secondary); TextField("Search people...", text: $search) }
				}
				.textCase(nil)
				if isLoading && users.isEmpty { ProgressView().frame(maxWidth: .infinity) }
				ForEach(filtered) { user in
					HStack {
						PersonRowView(user: user, showsChevron: false)
						Spacer(minLength: 8)
						if selected.contains(user.id) { Image(systemName: "checkmark.circle.fill").foregroundColor(.blue) }
					}
					.contentShape(Rectangle())
					.onTapGesture { toggle(user) }
				}
			}
			.navigationTitle("Select People")
			.toolbar {
				ToolbarItem(placement: .navigationBarLeading) { Button("Cancel") { dismiss() } }
				ToolbarItem(placement: .navigationBarTrailing) { Button("Add") { onDone(users.filter { selected.contains($0.id) }); dismiss() }.disabled(selected.isEmpty) }
			}
		}
		.task { await load() }
	}

	private func load() async { isLoading = true; do { let list = try await UserManagementService.shared.fetchAllUsers(); await MainActor.run { users = list; isLoading = false } } catch { isLoading = false } }
	private var filtered: [User] { let q = search.trimmingCharacters(in: .whitespacesAndNewlines); return q.isEmpty ? users : users.filter { ($0.displayName + " " + $0.email).localizedCaseInsensitiveContains(q) } }
	private func toggle(_ u: User) { if selected.contains(u.id) { selected.remove(u.id) } else { selected.insert(u.id) } }
}


