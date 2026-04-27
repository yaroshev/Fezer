import Foundation

@MainActor
final class OrganizationViewModel: ObservableObject {
    @Published var companies: [Company] = []
    @Published var people: [User] = []
    @Published var isLoadingCompanies = false
    @Published var isLoadingPeople = false
    @Published var errorMessage: String?

    private let companyService = CompanySupabaseService.shared
    private let searchService = SearchService.shared

    @Published var searchResults: [Company] = []
    @Published var isLoadingSearch = false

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

    func userFriendlyCompanyError(_ error: Error) -> String {
        let msg = error.localizedDescription
        if msg.contains("duplicate") || msg.contains("companies_name_key") {
            return "A company with this name already exists."
        }
        return msg
    }
}
