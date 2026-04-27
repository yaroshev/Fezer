import SwiftUI

struct OrganizationPeopleView: View {
	@ObservedObject var viewModel: OrganizationViewModel
	@Binding var searchText: String
	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		Group {
			if viewModel.isLoadingPeople && viewModel.people.isEmpty {
				loadingState
			} else if viewModel.people.isEmpty {
				emptyState
			} else {
				peopleList
			}
		}
		.task { await viewModel.loadPeople() }
		.refreshable { await viewModel.loadPeople() }
	}

	private var loadingState: some View {
		VStack(spacing: 0) {
			ProgressView()
				.progressViewStyle(.linear)
				.tint(.green)
			Spacer()
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var emptyState: some View {
		OrgEmptyState(
			icon: "person.2",
			title: "No People Yet",
			message: "Add members to your companies to see them here",
			action: nil,
			actionLabel: nil
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var peopleList: some View {
		List {
			ForEach(filteredPeople, id: \.id) { user in
				NavigationLink {
					ProfileView(user: user)
				} label: {
					personRow(user)
				}
				.listRowBackground(
					Color(UIColor.secondarySystemGroupedBackground)
						.overlay(colorScheme == .dark ? Color.black.opacity(0.18) : Color.white.opacity(0.22))
				)
			}
		}
		.listStyle(.insetGrouped)
		.contentMargins(.bottom, 80)
		.scrollDismissesKeyboard(.immediately)
	}

	private var filteredPeople: [User] {
		let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !q.isEmpty else { return viewModel.people }
		return viewModel.people.filter {
			$0.displayName.lowercased().contains(q) ||
			$0.email.lowercased().contains(q)
		}
	}

	private func personRow(_ user: User) -> some View {
		HStack(spacing: 14) {
			AsyncImageView(url: user.fullAvatarUrl, size: 44, cornerRadius: 22)

			VStack(alignment: .leading, spacing: 4) {
				Text(user.displayName)
					.font(.body.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)

				HStack(spacing: 6) {
					Text(user.email)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
					Text("·")
						.foregroundStyle(.quaternary)
					Text(user.role.displayName)
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
			}

			Spacer(minLength: 8)
		}
		.padding(.vertical, 8)
	}
}
