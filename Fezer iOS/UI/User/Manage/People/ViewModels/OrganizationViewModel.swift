import Foundation
import Combine

@MainActor
final class OrganizationViewModel: ObservableObject {
	@Published var companies: [Company] = []
	@Published var teams: [Team] = []
	@Published var people: [User] = []
	@Published var isLoadingCompanies = false
	@Published var isLoadingTeams = false
	@Published var isLoadingPeople = false
	@Published var errorMessage: String?

	private let companyService = CompanySupabaseService.shared
	private let teamManager = TeamManager.shared
	private let searchService = SearchService.shared
	private var teamsCancellable: AnyCancellable?

	@Published var searchResults: [Company] = []
	@Published var isLoadingSearch = false

	init() {
		teamsCancellable = teamManager.$teams
			.receive(on: DispatchQueue.main)
			.sink { [weak self] newTeams in
				self?.teams = newTeams
			}
	}

	func loadCompanies() async {
		isLoadingCompanies = true
		errorMessage = nil
		do {
			companies = try await companyService.fetchCompaniesCreatedByMe()
		} catch {
			errorMessage = error.localizedDescription
		}
		isLoadingCompanies = false
	}

	func searchCompanies(query: String) async {
		let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
		guard q.count >= 2 else {
			searchResults = []
			return
		}
		isLoadingSearch = true
		searchResults = await searchService.searchCompanies(query: q, limit: 20)
		isLoadingSearch = false
	}

	/// Updates a company in-place without refetching. Keeps list identity stable so navigation doesn't reset.
	func updateCompanyInPlace(_ updated: Company) {
		if let idx = companies.firstIndex(where: { $0.id == updated.id }) {
			companies[idx] = updated
		}
		if let idx = searchResults.firstIndex(where: { $0.id == updated.id }) {
			searchResults[idx] = updated
		}
	}

	/// Updates a team in-place without refetching. Keeps list stable so team doesn't disappear when navigating back.
	func updateTeamInPlace(_ updated: Team) {
		guard let idx = teams.firstIndex(where: { $0.id == updated.id }) else { return }
		var updatedTeams = teams
		updatedTeams[idx] = updated
		teams = updatedTeams
	}

	func loadTeams() async {
		isLoadingTeams = true
		errorMessage = nil
		await teamManager.loadTeams()
		teams = teamManager.teams
		errorMessage = teamManager.errorMessage
		isLoadingTeams = false
	}

	func loadPeople() async {
		isLoadingPeople = true
		errorMessage = nil
		do {
			people = try await companyService.fetchAllPeopleForUserCompanies()
		} catch {
			errorMessage = error.localizedDescription
		}
		isLoadingPeople = false
	}

	// MARK: - Quick Create (single-tap CRUD)

	func quickCreateCompany() async {
		guard let userId = AuthManager.shared.currentUser?.id else {
			errorMessage = "Not authenticated"
			return
		}
		var name = uniqueCompanyName(base: "New Company", existing: companies)
		do {
			_ = try await companyService.createCompany(name: name, createdBy: userId)
			await loadCompanies()
		} catch {
			// If duplicate (e.g. list was stale), retry with timestamp suffix
			let msg = error.localizedDescription
			if msg.contains("duplicate") || msg.contains("companies_name_key") {
				name = "New Company \(UUID().uuidString.prefix(8))"
				do {
					_ = try await companyService.createCompany(name: name, createdBy: userId)
					await loadCompanies()
				} catch {
					errorMessage = userFriendlyCompanyError(error)
				}
			} else {
				errorMessage = userFriendlyCompanyError(error)
			}
		}
	}

	/// Generates a unique company name (e.g. "New Company", "New Company 2", "New Company 3")
	private func uniqueCompanyName(base: String, existing: [Company]) -> String {
		let names = Set(existing.map { $0.name })
		var name = base
		var n = 1
		while names.contains(name) {
			n += 1
			name = "\(base) \(n)"
		}
		return name
	}

	/// Converts DB errors to user-friendly messages
	func userFriendlyCompanyError(_ error: Error) -> String {
		let msg = error.localizedDescription
		if msg.contains("duplicate") || msg.contains("companies_name_key") {
			return "A company with this name already exists."
		}
		return msg
	}

	/// Create a team under the given company. Call after user selects company (e.g. from CreateTeamSheet).
	func createTeamInCompany(_ companyId: UUID) async {
		guard let _ = await TeamManager.shared.createTeamInstant(companyId: companyId) else {
			errorMessage = TeamManager.shared.errorMessage ?? "Failed to create team"
			return
		}
		await loadTeams()
	}

	/// Organize teams by company (like tools by ownership). Teams without company go to "No company".
	func organizeTeamsByCompany(_ teams: [Team]) -> [TeamGroup] {
		let orphan = teams.filter { $0.companyId == nil }
		let byCompany = Dictionary(grouping: teams.filter { $0.companyId != nil }) { $0.companyId! }
		var groups: [TeamGroup] = []
		if !orphan.isEmpty {
			groups.append(TeamGroup(
				id: "no-company",
				displayName: "No company",
				icon: "person.3",
				companyId: nil,
				teams: orphan.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
			))
		}
		for (companyId, companyTeams) in byCompany.sorted(by: {
			($0.value.first?.companyName ?? "").localizedCaseInsensitiveCompare($1.value.first?.companyName ?? "") == .orderedAscending
		}) {
			let name = companyTeams.first?.companyName ?? companies.first { $0.id == companyId }?.name ?? "Company"
			groups.append(TeamGroup(
				id: companyId.uuidString,
				displayName: name,
				icon: "building.2",
				companyId: companyId,
				teams: companyTeams.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
			))
		}
		return groups
	}
}

// MARK: - Team Group (for company-based organization)
struct TeamGroup: Identifiable {
	let id: String
	let displayName: String
	let icon: String
	var companyId: UUID?
	let teams: [Team]
}
