import Foundation

struct SearchWorkspaceUseCase {
    struct Results {
        var projects: [Obj] = []
        var tools: [Obj] = []
        var supplies: [Obj] = []
        var people: [User] = []
        var companies: [Company] = []

        var isEmpty: Bool {
            projects.isEmpty && tools.isEmpty &&
            supplies.isEmpty && people.isEmpty && companies.isEmpty
        }
    }

    private let objectRepository = ObjectRepository()
    private let organizationRepository = OrganizationRepository()

    func execute(query: String, limit: Int = 12) async -> Results {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return Results() }

        async let projects = searchProjects(trimmed, limit: limit)
        async let tools = searchTools(query: trimmed, limit: limit)
        async let supplies = searchSupplies(query: trimmed, limit: limit)
        async let people = organizationRepository.searchPeople(query: trimmed, limit: limit)
        async let companies = organizationRepository.searchCompanies(query: trimmed, limit: limit)

        return await Results(projects: projects, tools: tools, supplies: supplies, people: people, companies: companies)
    }

    func searchTools(query: String, limit: Int = 20) async -> [Obj] {
        (try? await objectRepository.search(type: .tool, query: query, limit: limit)) ?? []
    }

    func searchSupplies(query: String, limit: Int = 20) async -> [Obj] {
        (try? await objectRepository.search(type: .supply, query: query, limit: limit)) ?? []
    }

    func searchPeople(query: String, limit: Int = 20) async -> [User] {
        await organizationRepository.searchPeople(query: query, limit: limit)
    }

    func searchCompanies(query: String, limit: Int = 20) async -> [Company] {
        await organizationRepository.searchCompanies(query: query, limit: limit)
    }

    private func searchProjects(_ query: String, limit: Int) async -> [Obj] {
        (try? await objectRepository.search(type: .project, query: query, limit: limit)) ?? []
    }

}
