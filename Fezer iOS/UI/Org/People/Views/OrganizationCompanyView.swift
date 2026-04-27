import SwiftUI

struct OrganizationCompanyView: View {
	@ObservedObject var viewModel: OrganizationViewModel
	@Binding var searchText: String
	@Environment(\.colorScheme) private var colorScheme

	private var isSearching: Bool {
		!searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	var body: some View {
		Group {
			if isSearching {
				searchContent
			} else {
				defaultContent
			}
		}
		.task { await viewModel.loadCompanies() }
		.refreshable { await viewModel.loadCompanies() }
		.task(id: searchText) {
			guard isSearching else {
				viewModel.searchResults = []
				return
			}
			await viewModel.searchCompanies(query: searchText)
		}
	}

	private var defaultContent: some View {
		Group {
			if viewModel.isLoadingCompanies && viewModel.companies.isEmpty {
				loadingState
			} else if viewModel.companies.isEmpty {
				emptyState
			} else {
				companyList(companies: viewModel.companies, canDeleteAll: true)
			}
		}
	}

	private var searchContent: some View {
		Group {
			if viewModel.isLoadingSearch && viewModel.searchResults.isEmpty {
				loadingState
			} else if viewModel.searchResults.isEmpty {
				searchEmptyState
			} else {
				companyList(companies: viewModel.searchResults, canDeleteAll: false)
			}
		}
	}

	private var searchEmptyState: some View {
		OrgEmptyState(
			icon: "magnifyingglass",
			title: "No Matching Companies",
			message: "Try a different search term",
			action: nil,
			actionLabel: nil
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var loadingState: some View {
		VStack(spacing: 0) {
			ProgressView()
				.progressViewStyle(.linear)
				.tint(.blue)
			Spacer()
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var emptyState: some View {
		OrgEmptyState(
			icon: "building.2",
			title: "No Companies Yet",
			message: "Tap + to create a company",
			action: nil,
			actionLabel: nil
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private func companyList(companies: [Company], canDeleteAll: Bool = true) -> some View {
		List {
			ForEach(companies) { company in
				companyRow(company, canDelete: canDeleteAll || company.createdBy == AuthManager.shared.currentUser?.id)
			}
		}
		.listStyle(.insetGrouped)
		.contentMargins(.bottom, 80)
		.scrollDismissesKeyboard(.immediately)
	}

	private func companyRow(_ company: Company, canDelete: Bool = true) -> some View {
		NavigationLink {
			CompanyDetailPlaceholderView(
				company: company,
				onUpdate: { updated in
					viewModel.updateCompanyInPlace(updated)
					// Refetch so list has fresh data (incl. avatar) when user re-enters — same as tools' inventory.loadTools
					Task { await viewModel.loadCompanies() }
					// If the edited name no longer matches search, clear it so the company stays visible
					let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
					if !q.isEmpty, !updated.name.lowercased().contains(q) {
						searchText = ""
					}
				},
				onDelete: { Task { await viewModel.loadCompanies() } }
			)
		} label: {
			HStack(spacing: 14) {
				CompanyAvatarView(company: company, size: 44)

				VStack(alignment: .leading, spacing: 4) {
					Text(company.name)
						.font(.body.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)

					HStack(spacing: 6) {
						OrgStatLabel(icon: "person.2", text: "\(company.memberCount) members")
						if !company.isActive {
							Text("·")
								.foregroundStyle(.quaternary)
							Text("Inactive")
								.font(.caption)
								.foregroundStyle(.orange)
						}
					}
				}

				Spacer(minLength: 8)
			}
			.padding(.vertical, 8)
		}
		.listRowBackground(
			Color(UIColor.secondarySystemGroupedBackground)
				.overlay(colorScheme == .dark ? Color.black.opacity(0.18) : Color.white.opacity(0.22))
		)
		.swipeActions(edge: .trailing, allowsFullSwipe: false) {
			if canDelete {
				Button(role: .destructive) {
					Task { await deleteCompany(company) }
				} label: { Label("Delete", systemImage: "trash") }
			}
		}
		.contextMenu {
			if canDelete {
				Button(role: .destructive) {
					Task { await deleteCompany(company) }
				} label: { Label("Delete", systemImage: "trash") }
			}
		}
	}

	private func deleteCompany(_ company: Company) async {
		do {
			try await CompanySupabaseService.shared.deleteCompany(id: company.id)
			await viewModel.loadCompanies()
		} catch {
			viewModel.errorMessage = viewModel.userFriendlyCompanyError(error)
		}
	}
}
