import SwiftUI
import Combine

// MARK: - Search Category

enum SearchCategory: String, CaseIterable, Identifiable {
    case projects, teams, tools, supplies, people, companies

    var id: String { rawValue }

    var label: String {
        switch self {
        case .projects:  "Projects"
        case .teams:     "Teams"
        case .tools:     "Tools"
        case .supplies:  "Supplies"
        case .people:    "People"
        case .companies: "Companies"
        }
    }

    var icon: String {
        switch self {
        case .projects:  "building.2.fill"
        case .teams:     "person.3.fill"
        case .tools:     "wrench.and.screwdriver.fill"
        case .supplies:  "shippingbox.fill"
        case .people:    "person.fill"
        case .companies: "building.fill"
        }
    }

    var color: Color {
        switch self {
        case .projects:  .blue
        case .teams:     .purple
        case .tools:     .orange
        case .supplies:  .teal
        case .people:    .indigo
        case .companies: .green
        }
    }
}

// MARK: - View Model

@MainActor
final class SearchViewModel: ObservableObject {

    // MARK: Published State

    @Published var query = ""
    @Published var isSearching = false
    @Published var hasSearched = false
    @Published var results = SearchService.Results()
    @Published var errorMessage: String?
    @Published var recentSearches: [String] = []
    @Published var activeFilter: SearchCategory?
    @Published var discoveryItem: SearchService.DiscoveryItem?
    @Published var isDiscovering = false

    // MARK: Computed

    var hasResults: Bool { !results.isEmpty }

    var filteredResults: SearchService.Results {
        guard let filter = activeFilter else { return results }
        var filtered = SearchService.Results()
        switch filter {
        case .projects:  filtered.projects  = results.projects
        case .teams:     filtered.teams     = results.teams
        case .tools:     filtered.tools     = results.tools
        case .supplies:  filtered.supplies  = results.supplies
        case .people:    filtered.people    = results.people
        case .companies: filtered.companies = results.companies
        }
        return filtered
    }

    func count(for category: SearchCategory) -> Int {
        switch category {
        case .projects:  results.projects.count
        case .teams:     results.teams.count
        case .tools:     results.tools.count
        case .supplies:  results.supplies.count
        case .people:    results.people.count
        case .companies: results.companies.count
        }
    }

    var activeCategories: [SearchCategory] {
        SearchCategory.allCases.filter { count(for: $0) > 0 }
    }

    // MARK: Private

    private let service = SearchService.shared
    private var searchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private let recentsKey = "fezer_recent_searches"
    private let maxRecents = 8

    // MARK: Init

    init() {
        loadRecents()

        $query
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                if value.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                    self?.searchTask?.cancel()
                    self?.clearResults()
                }
            }
            .store(in: &cancellables)

        $query
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] value in
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.count >= 2 {
                    self?.executeSearch(trimmed)
                }
            }
            .store(in: &cancellables)
    }

    // MARK: Search

    func executeSearch(_ q: String) {
        searchTask?.cancel()
        isSearching = true
        errorMessage = nil
        activeFilter = nil

        searchTask = Task {
            let searchResults = await service.search(query: q)
            guard !Task.isCancelled else { return }
            results = searchResults
            isSearching = false
            hasSearched = true
            addToRecents(q)
        }
    }

    // MARK: Discovery

    func discoverRandom() {
        guard !isDiscovering else { return }
        isDiscovering = true

        Task {
            let item = await service.fetchRandomDiscovery()
            isDiscovering = false
            discoveryItem = item
        }
    }

    // MARK: Query Helpers

    func clearQuery() {
        query = ""
        clearResults()
    }

    func selectRecent(_ term: String) {
        query = term
        executeSearch(term)
    }

    // MARK: Recent Searches

    func clearRecents() {
        recentSearches = []
        UserDefaults.standard.removeObject(forKey: recentsKey)
    }

    func removeRecent(_ term: String) {
        recentSearches.removeAll { $0 == term }
        UserDefaults.standard.set(recentSearches, forKey: recentsKey)
    }

    // MARK: Private Helpers

    private func clearResults() {
        results = SearchService.Results()
        hasSearched = false
        errorMessage = nil
        activeFilter = nil
    }

    private func addToRecents(_ term: String) {
        var recents = recentSearches
        recents.removeAll { $0.lowercased() == term.lowercased() }
        recents.insert(term, at: 0)
        if recents.count > maxRecents { recents = Array(recents.prefix(maxRecents)) }
        recentSearches = recents
        UserDefaults.standard.set(recents, forKey: recentsKey)
    }

    private func loadRecents() {
        recentSearches = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
    }
}
