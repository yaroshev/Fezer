import Foundation

final class SearchService {
    static let shared = SearchService()

    private let useCase = SearchWorkspaceUseCase()

    private init() {}

    // MARK: - Result Container

    struct Results {
        var projects: [Obj] = []
        var tools: [Tool] = []
        var supplies: [Supply] = []
        var people: [User] = []
        var companies: [Company] = []

        var isEmpty: Bool {
            projects.isEmpty && tools.isEmpty &&
            supplies.isEmpty && people.isEmpty && companies.isEmpty
        }

        var totalCount: Int {
            projects.count + tools.count +
            supplies.count + people.count + companies.count
        }
    }

    // MARK: - Parallel Search

    func search(query: String, limit: Int = 12) async -> Results {
        let result = await useCase.execute(query: query, limit: limit)
        return Results(
            projects: result.projects,
            tools: result.tools,
            supplies: result.supplies,
            people: result.people,
            companies: result.companies
        )
    }

    func searchPeople(query: String, limit: Int = 20) async -> [User] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        return await useCase.searchPeople(query: q, limit: limit)
    }

    func searchCompanies(query: String, limit: Int = 20) async -> [Company] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        return await useCase.searchCompanies(query: q, limit: limit)
    }
}

// MARK: - Equatable (`SwiftUI.onChange(of: searchViewModel.results)`)

extension SearchService.Results: Equatable {
    static func == (lhs: SearchService.Results, rhs: SearchService.Results) -> Bool {
        lhs.projects.map(\.id) == rhs.projects.map(\.id)
            && lhs.tools.map(\.id) == rhs.tools.map(\.id)
            && lhs.supplies.map(\.id) == rhs.supplies.map(\.id)
            && lhs.people.map(\.id) == rhs.people.map(\.id)
            && lhs.companies.map(\.id) == rhs.companies.map(\.id)
    }
}
