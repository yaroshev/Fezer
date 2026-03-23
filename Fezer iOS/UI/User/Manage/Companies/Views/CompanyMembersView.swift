import SwiftUI

struct CompanyMembersView: View {
	let company: Company
	var onMembersChanged: (() -> Void)?

	@State private var members: [CompanyMember] = []
	@State private var isLoading = true
	@State private var searchText = ""
	@State private var showingAddSheet = false
	@State private var memberToAssignPosition: CompanyMember?
	@State private var error: String?
	@ObservedObject private var permissions = PermissionEngine.shared

	private var canManageMembers: Bool {
		permissions.can(.orgManageMembers, in: .organization(id: company.id))
	}

	private var filteredMembers: [CompanyMember] {
		let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !q.isEmpty else { return members }
		return members.filter {
			$0.user.displayName.lowercased().contains(q) ||
			$0.user.email.lowercased().contains(q)
		}
	}

	var body: some View {
		VStack(spacing: 0) {
			OrgSearchBar(text: $searchText, placeholder: "Search members")
				.padding(.horizontal, 16)
				.padding(.vertical, 12)

			if isLoading {
				ProgressView()
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			} else if members.isEmpty {
				emptyState
			} else {
				membersList
			}
		}
		.background(Color(.systemGroupedBackground))
		.navigationTitle("Members")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button {
					showingAddSheet = true
				} label: {
					Image(systemName: "person.badge.plus")
				}
			}
		}
		.task { await loadMembers() }
		.refreshable { await loadMembers() }
		.sheet(isPresented: $showingAddSheet) {
			AddCompanyMemberSheet(company: company) {
				showingAddSheet = false
				Task { await loadMembers() }
				onMembersChanged?()
			}
		}
		.alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
			Button("OK", role: .cancel) { error = nil }
		} message: {
			if let error { Text(error) }
		}
	}

	private var emptyState: some View {
		OrgEmptyState(
			icon: "person.2",
			title: "No members",
			message: "Add members to this company",
			action: { showingAddSheet = true },
			actionLabel: "Add Member"
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var membersList: some View {
		List {
			ForEach(filteredMembers) { member in
				NavigationLink {
					CompanyMemberDetailView(member: member, company: company)
				} label: {
					HStack(spacing: 12) {
						AsyncImageView(url: member.user.fullAvatarUrl, size: 40, cornerRadius: 20)
						VStack(alignment: .leading, spacing: 2) {
							Text(member.user.displayName)
								.font(.subheadline.weight(.medium))
							HStack(spacing: 4) {
								Text(member.user.email)
									.font(.caption)
									.foregroundStyle(.secondary)
								if let pos = member.positionName, !pos.isEmpty {
									Text("·")
										.font(.caption)
										.foregroundStyle(.tertiary)
									Text(pos)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
							}
						}
						Spacer()
					}
					.padding(.vertical, 4)
				}
				.contextMenu {
					if canManageMembers {
						Button {
							memberToAssignPosition = member
						} label: {
							Label("Assign Position", systemImage: "person.badge.key")
						}
					}
				}
			}
		}
		.listStyle(.insetGrouped)
		.sheet(item: $memberToAssignPosition) { member in
			AssignPositionSheet(
				company: company,
				member: member,
				onDismiss: {
					memberToAssignPosition = nil
					Task { await loadMembers() }
					onMembersChanged?()
				}
			)
		}
	}

	private func loadMembers() async {
		isLoading = true
		error = nil
		do {
			members = try await CompanySupabaseService.shared.fetchMembers(companyId: company.id)
		} catch {
			self.error = error.localizedDescription
		}
		isLoading = false
	}
}

// MARK: - Add Company Member Sheet

private struct AddCompanyMemberSheet: View {
	let company: Company
	var onDismiss: () -> Void

	@State private var searchText = ""
	@State private var searchResults: [User] = []
	@State private var memberIds: Set<UUID> = []
	@State private var isSearching = false
	@State private var addingUserId: UUID?
	@State private var error: String?
	@State private var showingInviteSheet = false
	@State private var addedCount = 0
	@Environment(\.dismiss) private var dismiss

	private var filteredResults: [User] {
		searchResults.filter { !memberIds.contains($0.id) }
	}

	var body: some View {
		NavigationStack {
			VStack(spacing: 0) {
				OrgSearchBar(text: $searchText, placeholder: "Search by name or email…")
					.padding(.horizontal, 16)
					.padding(.vertical, 12)

				if searchText.count < 2 {
					searchPromptView
				} else if isSearching {
					ProgressView()
						.frame(maxWidth: .infinity, maxHeight: .infinity)
				} else if filteredResults.isEmpty {
					emptyResultsView
				} else {
					userResultsList
				}
			}
			.background(Color(.systemGroupedBackground))
			.navigationTitle("Add Member")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Done") {
						if addedCount > 0 { onDismiss() }
						dismiss()
					}
				}
				ToolbarItem(placement: .primaryAction) {
					Button {
						showingInviteSheet = true
					} label: {
						Label("Invite by email", systemImage: "envelope.badge")
					}
				}
			}
			.task(id: searchText) {
				await performSearch()
			}
			.task {
				await loadMemberIds()
			}
			.sheet(isPresented: $showingInviteSheet) {
				CompanyInviteSheet(company: company)
			}
			.alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
				Button("OK", role: .cancel) { error = nil }
			} message: {
				if let error { Text(error) }
			}
		}
	}

	private var searchPromptView: some View {
		VStack(spacing: 16) {
			Image(systemName: "person.crop.circle.badge.plus")
				.font(.system(size: 48))
				.foregroundStyle(.tertiary)
			Text("Type 2+ characters to find people")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Text("Anyone with a Fezer account will appear here")
				.font(.caption)
				.foregroundStyle(.tertiary)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var emptyResultsView: some View {
		VStack(spacing: 12) {
			Image(systemName: searchResults.isEmpty ? "magnifyingglass" : "checkmark.circle")
				.font(.system(size: 40))
				.foregroundStyle(.tertiary)
			Text(searchResults.isEmpty ? "No results" : "All matches already in company")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			if !searchResults.isEmpty {
				Button("Invite by email instead") {
					showingInviteSheet = true
				}
				.font(.subheadline.weight(.medium))
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var userResultsList: some View {
		List {
			ForEach(filteredResults, id: \.id) { user in
				Button {
					Task { await addUser(user) }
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
						if addingUserId == user.id {
							ProgressView().scaleEffect(0.8)
						} else {
							Image(systemName: "plus.circle.fill")
								.font(.title3)
								.foregroundStyle(.blue)
						}
					}
					.padding(.vertical, 6)
				}
				.buttonStyle(.plain)
				.disabled(addingUserId != nil)
			}
		}
		.listStyle(.insetGrouped)
	}

	private func loadMemberIds() async {
		do {
			let members = try await CompanySupabaseService.shared.fetchMembers(companyId: company.id)
			memberIds = Set(members.map(\.userId))
		} catch {
			self.error = error.localizedDescription
		}
	}

	private func performSearch() async {
		let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard q.count >= 2 else {
			searchResults = []
			return
		}
		try? await Task.sleep(nanoseconds: 250_000_000)
		guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == q else { return }
		isSearching = true
		searchResults = []
		do {
			let people = await SearchService.shared.searchPeople(query: q, limit: 25)
			searchResults = people
		}
		isSearching = false
	}

	private func addUser(_ user: User) async {
		addingUserId = user.id
		error = nil
		do {
			try await CompanySupabaseService.shared.addMember(companyId: company.id, user: user, positionId: nil)
			UIImpactFeedbackGenerator(style: .light).impactOccurred()
			addedCount += 1
			memberIds.insert(user.id)
			searchResults.removeAll { $0.id == user.id }
		} catch {
			self.error = error.localizedDescription
		}
		addingUserId = nil
	}
}

// MARK: - Assign Position Sheet

private struct AssignPositionSheet: View {
	let company: Company
	let member: CompanyMember
	var onDismiss: () -> Void

	@State private var positions: [Position] = []
	@State private var selectedPositionId: UUID?
	@State private var isLoading = true
	@State private var isSaving = false
	@State private var error: String?
	@Environment(\.dismiss) private var dismiss

	var body: some View {
		NavigationStack {
			mainContent
				.navigationTitle("Assign Position")
				.navigationBarTitleDisplayMode(.inline)
				.toolbar { toolbarContent }
				.task { await loadPositions() }
				.onAppear { selectedPositionId = member.positionId }
				.alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
					Button("OK", role: .cancel) { error = nil }
				} message: {
					if let error { Text(error) }
				}
		}
	}

	@ViewBuilder
	private var mainContent: some View {
		if isLoading {
			ProgressView()
				.frame(maxWidth: .infinity, maxHeight: .infinity)
		} else {
			List {
				memberSection
				positionSection
			}
			.listStyle(.insetGrouped)
		}
	}

	private var memberSection: some View {
		Section {
			HStack(spacing: 12) {
				AsyncImageView(url: member.user.fullAvatarUrl, size: 44, cornerRadius: 22)
				VStack(alignment: .leading, spacing: 2) {
					Text(member.user.displayName)
						.font(.headline)
					Text(member.user.email)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.padding(.vertical, 4)
		}
	}

	@ViewBuilder
	private var positionSection: some View {
		Section {
			Button("No position") {
				selectedPositionId = nil
			}
			.foregroundStyle(selectedPositionId == nil ? Color.accentColor : .primary)

			ForEach(positions) { pos in
				positionRow(pos)
			}
		} header: {
			Text("Position")
		}
	}

	private func positionRow(_ pos: Position) -> some View {
		let isSelected = selectedPositionId == pos.id
		return Button {
			selectedPositionId = pos.id
		} label: {
			HStack {
				Text(pos.name)
				Spacer()
				if isSelected {
					Image(systemName: "checkmark.circle.fill")
						.foregroundStyle(Color.accentColor)
				}
			}
		}
		.foregroundStyle(.primary)
	}

	@ToolbarContentBuilder
	private var toolbarContent: some ToolbarContent {
		ToolbarItem(placement: .cancellationAction) {
			Button("Cancel") {
				onDismiss()
				dismiss()
			}
		}
		ToolbarItem(placement: .confirmationAction) {
			Button("Save") {
				Task { await save() }
			}
			.fontWeight(.semibold)
			.disabled(isSaving)
		}
	}

	private func loadPositions() async {
		isLoading = true
		do {
			positions = try await PositionService.shared.fetchPositions(companyId: company.id)
		} catch {
			self.error = error.localizedDescription
		}
		isLoading = false
	}

	private func save() async {
		guard selectedPositionId != member.positionId else {
			onDismiss()
			dismiss()
			return
		}
		isSaving = true
		error = nil
		do {
			try await CompanySupabaseService.shared.updateMemberPosition(companyId: company.id, userId: member.userId, positionId: selectedPositionId)
			onDismiss()
			dismiss()
		} catch {
			self.error = error.localizedDescription
		}
		isSaving = false
	}
}
