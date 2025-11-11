import SwiftUI

struct CompanyDetailView: View {
	let company: Company
	@State private var members: [User] = []
	@State private var isLoading = false
	@State private var showingAdd = false
	@State private var errorMessage: String?

	var body: some View {
		List {
			if isLoading && members.isEmpty { ProgressView().frame(maxWidth: .infinity) }
			ForEach(members) { user in
				PersonRowView(user: user, showsChevron: false)
					.listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) { Task { await remove(user) } } label: { Label("Remove", systemImage: "trash") }
					}
			}
		}
		.listStyle(.insetGrouped)
		.scrollContentBackground(.hidden)
		.background(Color(.systemGroupedBackground))
		.navigationTitle(company.name)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) { Button { showingAdd = true } label: { Image(systemName: "plus") } }
		}
		.task { await load() }
		.refreshable { await load() }
		.sheet(isPresented: $showingAdd) { PeoplePickerSheet(onDone: { selected in Task { await add(selected) } }) }
	}

	private func load() async {
		isLoading = true
		do {
			let list = try await CompanySupabaseService.shared.fetchMembers(companyId: company.id)
			await MainActor.run { members = list; isLoading = false }
		} catch {
			await MainActor.run { errorMessage = error.localizedDescription; isLoading = false }
		}
	}

	private func add(_ users: [User]) async {
		for u in users { try? await CompanyManager.shared.addMember(companyId: company.id, user: u) }
		await load()
	}

	private func remove(_ user: User) async {
		_ = await CompanyManager.shared.removeMember(companyId: company.id, userId: user.id)
		await load()
	}
}


