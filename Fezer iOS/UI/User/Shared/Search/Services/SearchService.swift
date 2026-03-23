import Foundation
import Supabase

final class SearchService {
    static let shared = SearchService()

    private let supabase = SupabaseService.shared.supabaseClient
    private let iso = ISO8601DateFormatter()

    private init() {}

    // MARK: - Result Container

    struct Results {
        var projects: [Project] = []
        var teams: [Team] = []
        var tools: [Tool] = []
        var supplies: [Supply] = []
        var people: [User] = []
        var companies: [Company] = []

        var isEmpty: Bool {
            projects.isEmpty && teams.isEmpty && tools.isEmpty &&
            supplies.isEmpty && people.isEmpty && companies.isEmpty
        }

        var totalCount: Int {
            projects.count + teams.count + tools.count +
            supplies.count + people.count + companies.count
        }
    }

    // MARK: - Discovery

    struct DiscoveryItem: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let entityType: String
    }

    // MARK: - Parallel Search

    func search(query: String, limit: Int = 12) async -> Results {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return Results() }

        async let p  = searchProjects(q, limit: limit)
        async let te = searchTeams(q, limit: limit)
        async let to = searchTools(q, limit: limit)
        async let s  = searchSupplies(q, limit: limit)
        async let u  = searchPeople(q, limit: limit)
        async let c  = searchCompanies(q, limit: limit)

        return await Results(
            projects: p, teams: te, tools: to,
            supplies: s, people: u, companies: c
        )
    }
    
    /// Search people by name or email. Returns real users in the app. Min 2 chars.
    func searchPeople(query: String, limit: Int = 20) async -> [User] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        return await searchPeople(q, limit: limit)
    }

    /// Search companies by name. Returns companies matching the query. Min 2 chars.
    func searchCompanies(query: String, limit: Int = 20) async -> [Company] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        return await searchCompanies(q, limit: limit)
    }

    // MARK: - Random Discovery

    func fetchRandomDiscovery() async -> DiscoveryItem? {
        for table in ["projects", "teams", "tools", "people"].shuffled() {
            if let item = await randomItem(from: table) { return item }
        }
        return nil
    }
}

// MARK: - Individual Entity Searches

private extension SearchService {

    func searchProjects(_ q: String, limit: Int) async -> [Project] {
        do {
            let data = try await supabase
                .from("projects")
                .select("""
                    id, name, description, location, assigned_manager_id, company_id, is_active, created_at,
                    manager:assigned_manager_id(first_name, last_name)
                """)
                .or("name.ilike.%\(q)%,location.ilike.%\(q)%,description.ilike.%\(q)%")
                .order("name")
                .limit(limit)
                .execute()

            guard let records = try? JSONDecoder().decode(
                [ProjectWithManagerResponse].self, from: data.data
            ) else { return [] }

            return records.compactMap { r in
                guard let id = UUID(uuidString: r.id),
                      let createdAt = iso.date(from: r.created_at) else { return nil }
                let managerName = r.manager.flatMap { m in
                    [m.first_name, m.last_name].compactMap { $0 }.joined(separator: " ")
                }.flatMap { $0.isEmpty ? nil : $0 }
                return Project(
                    id: id, name: r.name, description: r.description,
                    location: r.location,
                    assignedManagerId: r.assigned_manager_id.flatMap(UUID.init(uuidString:)),
                    companyId: r.company_id.flatMap(UUID.init(uuidString:)),
                    isActive: r.is_active, createdAt: createdAt, managerName: managerName
                )
            }
        } catch { return [] }
    }

    func searchTeams(_ q: String, limit: Int) async -> [Team] {
        do {
            let records: [TeamWithCreatorResponse] = try await supabase
                .schema("api")
                .from("teams")
                .select("""
                    id, name, description, created_by, created_at, updated_at,
                    company_id, company:companies!teams_company_id_fkey(name),
                    creator:users!teams_created_by_fkey(first_name, last_name)
                """)
                .or("name.ilike.%\(q)%,description.ilike.%\(q)%")
                .order("name")
                .limit(limit)
                .execute()
                .value

            return records.compactMap { r in
                guard let id = UUID(uuidString: r.id),
                      let createdBy = UUID(uuidString: r.created_by),
                      let createdAt = iso.date(from: r.created_at),
                      let updatedAt = iso.date(from: r.updated_at) else { return nil }
                let createdByName = r.creator.flatMap { c in
                    [c.first_name, c.last_name].compactMap { $0 }.joined(separator: " ")
                }.flatMap { $0.isEmpty ? nil : $0 }
                return Team(
                    id: id, name: r.name, description: r.description,
                    createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt,
                    companyId: r.company_id.flatMap(UUID.init(uuidString:)),
                    companyName: r.company?.name, createdByName: createdByName,
                    memberCount: r.member_count ?? 0
                )
            }
        } catch { return [] }
    }

    func searchTools(_ q: String, limit: Int) async -> [Tool] {
        do {
            let data = try await supabase
                .schema("api")
                .from("tools")
                .select("""
                    id, name, qr_code, status, assigned_to, category_id, tag_names,
                    purchase_price, serial_number, project_id, created_at,
                    projects:project_id(name, location),
                    tool_categories:category_id(name)
                """)
                .or("name.ilike.%\(q)%,serial_number.ilike.%\(q)%")
                .order("name")
                .limit(limit)
                .execute()

            let records = try JSONDecoder().decode(
                [ToolWithProjectResponse].self, from: data.data
            )
            return records.compactMap { $0.toTool() }
        } catch { return [] }
    }

    func searchSupplies(_ q: String, limit: Int) async -> [Supply] {
        do {
            let data = try await supabase
                .schema("api")
                .from("supplies")
                .select("""
                    id, name, qr_code, status, assigned_to, category,
                    purchase_price, serial_number, project_id, created_at,
                    projects:project_id(name, location)
                """)
                .or("name.ilike.%\(q)%,category.ilike.%\(q)%,serial_number.ilike.%\(q)%")
                .order("name")
                .limit(limit)
                .execute()

            let records = try JSONDecoder().decode(
                [SupplySearchResponse].self, from: data.data
            )
            return records.compactMap { $0.toSupply(iso: iso) }
        } catch { return [] }
    }

    func searchPeople(_ q: String, limit: Int) async -> [User] {
        do {
            let data = try await supabase
                .schema("api")
                .from("users")
                .select("id, email, first_name, last_name, role, phone_number, avatar_url, department, position")
                .or("first_name.ilike.%\(q)%,last_name.ilike.%\(q)%,email.ilike.%\(q)%")
                .order("first_name")
                .limit(limit)
                .execute()

            guard let records = try? JSONDecoder().decode(
                [UserResponseWithNames].self, from: data.data
            ) else { return [] }

            return records.compactMap { r in
                guard let id = UUID(uuidString: r.id) else { return nil }
                return User(
                    id: id, email: r.email, firstName: r.first_name,
                    lastName: r.last_name,
                    role: User.UserRole(rawValue: r.role) ?? .user,
                    phoneNumber: r.phone_number, avatarUrl: r.avatar_url,
                    department: r.department, position: r.position
                )
            }
        } catch { return [] }
    }

    func searchCompanies(_ q: String, limit: Int) async -> [Company] {
        do {
            let records: [CompanyResponse] = try await supabase
                .schema("api")
                .from("companies")
                .select("id, name, is_active, created_at, created_by, updated_at")
                .or("name.ilike.%\(q)%")
                .order("name")
                .limit(limit)
                .execute()
                .value

            return records.compactMap { r in
                guard let id = UUID(uuidString: r.id),
                      let createdBy = UUID(uuidString: r.created_by),
                      let createdAt = iso.date(from: r.created_at),
                      let updatedAt = iso.date(from: r.updated_at) else { return nil }
                return Company(
                    id: id, name: r.name, isActive: r.is_active,
                    createdAt: createdAt, createdBy: createdBy, updatedAt: updatedAt
                )
            }
        } catch { return [] }
    }
}

// MARK: - Random Discovery Queries

private extension SearchService {

    func randomItem(from table: String) async -> DiscoveryItem? {
        do {
            switch table {
            case "projects":
                let records: [ProjectResponse] = try await supabase
                    .from("projects")
                    .select("id, name, description, location, is_active, created_at, assigned_manager_id")
                    .eq("is_active", value: true)
                    .limit(30)
                    .execute()
                    .value
                guard let r = records.randomElement() else { return nil }
                return DiscoveryItem(
                    title: r.name,
                    subtitle: r.location ?? r.description ?? "Project",
                    icon: "building.2.fill", entityType: "projects"
                )

            case "teams":
                let records: [TeamResponse] = try await supabase
                    .schema("api")
                    .from("teams")
                    .select("id, name, description, created_at, created_by, updated_at")
                    .limit(30)
                    .execute()
                    .value
                guard let r = records.randomElement() else { return nil }
                return DiscoveryItem(
                    title: r.name,
                    subtitle: r.description ?? "Team",
                    icon: "person.3.fill", entityType: "teams"
                )

            case "tools":
                let data = try await supabase
                    .schema("api")
                    .from("tools")
                    .select("id, name, qr_code, status, category_id, created_at, tool_categories:category_id(name)")
                    .limit(30)
                    .execute()
                let records = try JSONDecoder().decode([ToolResponse].self, from: data.data)
                guard let r = records.randomElement() else { return nil }
                return DiscoveryItem(
                    title: r.name,
                    subtitle: r.tool_categories?.name ?? ToolStatus(rawValue: r.status ?? "")?.displayName ?? "Tool",
                    icon: "wrench.and.screwdriver.fill", entityType: "tools"
                )

            case "people":
                let data = try await supabase
                    .schema("api")
                    .from("users")
                    .select("id, email, first_name, last_name, position, department, role")
                    .limit(30)
                    .execute()
                guard let records = try? JSONDecoder().decode(
                    [UserResponseWithNames].self, from: data.data
                ), let r = records.randomElement() else { return nil }
                let name = [r.first_name, r.last_name].compactMap { $0 }.joined(separator: " ")
                return DiscoveryItem(
                    title: name.isEmpty ? r.email : name,
                    subtitle: r.position ?? r.department ?? r.role,
                    icon: "person.fill", entityType: "people"
                )

            default: return nil
            }
        } catch { return nil }
    }
}

// MARK: - Supply Search Response

private struct SupplySearchResponse: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let projects: ProjectInfo?

    struct ProjectInfo: Codable {
        let name: String?
        let location: String?
    }

    func toSupply(iso: ISO8601DateFormatter? = nil) -> Supply? {
        guard let uid = UUID(uuidString: id) else { return nil }
        let date = Formatters.parseISO8601(created_at)
        return Supply(
            id: uid, name: name, qrCode: qr_code,
            status: ItemStatus(rawValue: status ?? "available") ?? .available,
            assignedTo: assigned_to.flatMap(UUID.init(uuidString:)),
            category: category, purchasePrice: purchase_price,
            serialNumber: serial_number,
            projectId: project_id.flatMap(UUID.init(uuidString:)),
            createdAt: date,
            projectName: projects?.name, projectLocation: projects?.location
        )
    }
}
