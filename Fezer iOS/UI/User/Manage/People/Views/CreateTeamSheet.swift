import SwiftUI

/// Sheet for creating a team. Requires company selection when multiple companies exist.
/// Auto-selects company when only one exists. Shows "Create a company first" when none exist.
struct CreateTeamSheet: View {
	let companies: [Company]
	var onCreate: (UUID?) -> Void
	var onDismiss: () -> Void

	@Environment(\.dismiss) private var dismiss
	@State private var selectedCompanyId: UUID?
	@State private var isCreating = false

	private var hasSingleCompany: Bool { companies.count == 1 }
	private var hasNoCompanies: Bool { companies.isEmpty }

	var body: some View {
		NavigationStack {
			Group {
				if hasNoCompanies {
					noCompaniesView
				} else if hasSingleCompany {
					singleCompanyView
				} else {
					companyPickerView
				}
			}
			.navigationTitle("New Team")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") {
						onDismiss()
						dismiss()
					}
				}
				if hasSingleCompany {
					ToolbarItem(placement: .confirmationAction) {
						Button("Create") {
							createWithCompany(companies.first!.id)
						}
						.disabled(isCreating)
					}
				} else if !hasNoCompanies, let cid = selectedCompanyId {
					ToolbarItem(placement: .confirmationAction) {
						Button("Create") {
							createWithCompany(cid)
						}
						.disabled(isCreating)
					}
				}
			}
		}
		.onAppear {
			if hasSingleCompany {
				selectedCompanyId = companies.first!.id
			} else if companies.count > 1, selectedCompanyId == nil {
				selectedCompanyId = companies.first?.id
			}
		}
	}

	private var noCompaniesView: some View {
		ContentUnavailableView(
			"No Companies",
			systemImage: "building.2",
			description: Text("Create a company first, then you can add teams to it.")
		)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var singleCompanyView: some View {
		VStack(spacing: 20) {
			if let company = companies.first {
				HStack(spacing: 14) {
					CompanyAvatarView(company: company, size: 56)
					VStack(alignment: .leading, spacing: 4) {
						Text(company.name)
							.font(.title3.weight(.semibold))
						Text("Team will be created under this company")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer()
				}
				.padding()
				.background(Color(.secondarySystemGroupedBackground))
				.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
			}
		}
		.padding()
	}

	private var companyPickerView: some View {
		List(companies) { company in
			Button {
				selectedCompanyId = company.id
			} label: {
				HStack(spacing: 14) {
					CompanyAvatarView(company: company, size: 44)
					Text(company.name)
						.font(.body.weight(.medium))
						.foregroundStyle(.primary)
					Spacer()
					if selectedCompanyId == company.id {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(.blue)
					}
				}
				.padding(.vertical, 4)
			}
			.buttonStyle(.plain)
		}
		.listStyle(.insetGrouped)
	}

	private func createWithCompany(_ companyId: UUID) {
		guard !isCreating else { return }
		isCreating = true
		onCreate(companyId)
		onDismiss()
		dismiss()
	}
}
