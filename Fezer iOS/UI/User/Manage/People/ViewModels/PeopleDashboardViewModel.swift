import Combine
import Foundation

@MainActor
final class PeopleDashboardViewModel: ObservableObject {
	static let shared = PeopleDashboardViewModel()

	enum Segment: Int, CaseIterable, Identifiable {
		case companies
		case teams
		case people

		var id: Int { rawValue }

		var title: String {
			switch self {
			case .companies:
				return "Companies"
			case .teams:
				return "Teams"
			case .people:
				return "People"
			}
		}
	}

	struct Metrics: Equatable {
		var totalPeople: Int = 0
		var clockedInPeople: Int = 0
		var activeProjects: Int = 0
		var companyCount: Int = 0
		var teamCount: Int = 0

		static let empty = Metrics()
	}

	struct PersonStatus: Equatable {
		enum State: Equatable {
			case offShift
			case clockedIn
		}

		let state: State
		let summary: String
		let projectId: UUID?
		let projectName: String?
		let clockInTime: Date?
		let clockOutTime: Date?
		let session: ClockInSession?
		let notes: String?

		var isClockedIn: Bool { state == .clockedIn }

		static let offline = PersonStatus(
			state: .offShift,
			summary: "Not clocked in",
			projectId: nil,
			projectName: nil,
			clockInTime: nil,
			clockOutTime: nil,
			session: nil,
			notes: nil
		)

		static func make(from sessions: [ClockInSession], projects: [UUID: Project]) -> PersonStatus {
			if let active = sessions.first(where: { $0.isActive }) {
				let projectName = projects[active.projectId]?.displayName ?? "Project"
				let timeLabel = PersonStatus.timeFormatter.string(from: active.clockInTime)
				let summary = "Clocked in • \(projectName) • since \(timeLabel)"
				return PersonStatus(
					state: .clockedIn,
					summary: summary,
					projectId: active.projectId,
					projectName: projectName,
					clockInTime: active.clockInTime,
					clockOutTime: active.clockOutTime,
					session: active,
					notes: active.notes
				)
			}

			if let recent = sessions.first {
				let projectName = projects[recent.projectId]?.displayName ?? "Project"
				let referenceDate = recent.clockOutTime ?? recent.clockInTime
				let relative = PersonStatus.relativeFormatter.localizedString(for: referenceDate, relativeTo: Date())
				let summary = "Off shift • last at \(projectName) (\(relative))"
				return PersonStatus(
					state: .offShift,
					summary: summary,
					projectId: recent.projectId,
					projectName: projectName,
					clockInTime: recent.clockInTime,
					clockOutTime: recent.clockOutTime,
					session: recent,
					notes: recent.notes
				)
			}

			return PersonStatus.offline
		}

		private static let timeFormatter: DateFormatter = {
			let formatter = DateFormatter()
			formatter.timeStyle = .short
			return formatter
		}()

		private static let relativeFormatter: RelativeDateTimeFormatter = {
			let formatter = RelativeDateTimeFormatter()
			formatter.unitsStyle = .short
			return formatter
		}()

		static func == (lhs: PersonStatus, rhs: PersonStatus) -> Bool {
			lhs.state == rhs.state &&
			lhs.summary == rhs.summary &&
			lhs.projectId == rhs.projectId &&
			lhs.projectName == rhs.projectName &&
			lhs.clockInTime == rhs.clockInTime &&
			lhs.clockOutTime == rhs.clockOutTime &&
			lhs.notes == rhs.notes
		}
	}

	struct CompanyNode: Identifiable, Equatable {
		let company: Company
		let teams: [Team]
		let memberCount: Int

		var id: UUID { company.id }

		var name: String { company.name }

		var activeTeamCount: Int { teams.count }
	}

	@Published var searchText: String = "" {
		didSet { applyFilters() }
	}
	@Published var selectedSegment: Segment = .people

	@Published private(set) var isLoading = false
	@Published private(set) var errorMessage: String?

	@Published private(set) var users: [User] = []
	@Published private(set) var filteredUsers: [User] = []

	@Published private(set) var companies: [Company] = []
	@Published private(set) var filteredCompanies: [Company] = []

	@Published private(set) var teams: [Team] = []
	@Published private(set) var filteredTeams: [Team] = []

	@Published private(set) var companyNodes: [CompanyNode] = []
	@Published private(set) var orphanTeams: [Team] = []

	@Published private(set) var userStatuses: [UUID: PersonStatus] = [:]
	@Published private(set) var metrics: Metrics = .empty
	@Published private(set) var lastUpdated: Date?

	@Published private(set) var teamMembersByTeam: [UUID: [TeamMember]] = [:]

	private let userService = UserManagementService.shared
	private let companyManager = CompanyManager.shared
	private let teamManager = TeamManager.shared
	private let projectService = ProjectSupabaseService.shared

	private var cancellables: Set<AnyCancellable> = []
	private var projectsById: [UUID: Project] = [:]

	private init() {
		bindCompanyManager()
		bindTeamManager()
	}

	func load(force: Bool = false) async {
		if isLoading && !force { return }

		isLoading = true
		errorMessage = nil

		defer {
			isLoading = false
			lastUpdated = Date()
		}

		await loadUsers()
		await loadCompanies()
		await loadTeams()
		await loadProjects()

		applyFilters()
		recomputeHierarchy()
		computeMetrics()

		await loadStatuses(for: users)
	}

	func refresh() async {
		await load(force: true)
	}

	func clearError() {
		errorMessage = nil
	}

	func clearSearch() {
		if !searchText.isEmpty {
			searchText = ""
		}
	}

	func status(for userId: UUID) -> PersonStatus? {
		userStatuses[userId]
	}

	func teams(for userId: UUID) -> [Team] {
		teamMembersByTeam.compactMap { teamId, members in
			guard members.contains(where: { $0.userId == userId }) else { return nil }
			return teams.first(where: { $0.id == teamId })
		}
	}

	func squadMemberships(for userId: UUID) -> [Squad] {
		let squadDictionaries = teamManager.squads
		return squadDictionaries.values.flatMap { $0 }.filter { squad in
			let members = teamManager.squadMembers[squad.id] ?? []
			return members.contains { $0.userId == userId }
		}
	}

	func company(for user: User) -> Company? {
		guard let companyName = user.companyName else { return nil }
		return companies.first { $0.name.caseInsensitiveCompare(companyName) == .orderedSame }
	}

	func companyNode(for companyId: UUID) -> CompanyNode? {
		companyNodes.first { $0.id == companyId }
	}

	func project(for id: UUID) -> Project? {
		projectsById[id]
	}

	func teamMembers(for teamId: UUID) -> [TeamMember] {
		teamMembersByTeam[teamId] ?? []
	}

	private func loadUsers() async {
		do {
			let fetched = try await userService.fetchAllUsers()
			users = fetched
		} catch {
			errorMessage = error.localizedDescription
			users = []
		}
	}

	private func loadCompanies() async {
		await companyManager.load()
		companies = companyManager.companies
	}

	private func loadTeams() async {
		await teamManager.loadTeams()
		teams = teamManager.teams
		teamMembersByTeam = teamManager.teamMembers
	}

	private func loadProjects() async {
		do {
			let projects = try await projectService.fetchProjects(includeInactive: true)
			projectsById = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
		} catch {
			if errorMessage == nil {
				errorMessage = error.localizedDescription
			}
		}
	}

	private func loadStatuses(for people: [User]) async {
		guard !people.isEmpty else {
			userStatuses = [:]
			computeMetrics()
			return
		}

		let projects = projectsById

		await withTaskGroup(of: (UUID, PersonStatus).self) { group in
			for user in people {
				group.addTask {
					let status = await PeopleDashboardViewModel.buildStatus(for: user, projects: projects)
					return (user.id, status)
				}
			}

			var statuses: [UUID: PersonStatus] = [:]

			for await (id, status) in group {
				statuses[id] = status
			}

			userStatuses = statuses
			computeMetrics()
		}
	}

	private static func buildStatus(for user: User, projects: [UUID: Project]) async -> PersonStatus {
		do {
			let sessions = try await ClockInOutSupabaseService.shared.fetchUserSessions(userId: user.id)
			return PersonStatus.make(from: sessions, projects: projects)
		} catch {
			return PersonStatus.offline
		}
	}

	private func applyFilters() {
		let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

		if trimmed.isEmpty {
			filteredUsers = users
			filteredCompanies = companies
			filteredTeams = teams
		} else {
			filteredUsers = users.filter { user in
				let name = user.displayName.lowercased()
				let email = user.email.lowercased()
				let criteria = trimmed.lowercased()
				if name.contains(criteria) || email.contains(criteria) {
					return true
				}
				if let company = user.companyName?.lowercased(), company.contains(criteria) {
					return true
				}
				let memberships = teams(for: user.id).map { $0.name.lowercased() }
				return memberships.contains(where: { $0.contains(criteria) })
			}

			filteredCompanies = companies.filter { company in
				company.name.localizedCaseInsensitiveContains(trimmed)
			}

			filteredTeams = teams.filter { team in
				if team.name.localizedCaseInsensitiveContains(trimmed) {
					return true
				}
				if let description = team.description, description.localizedCaseInsensitiveContains(trimmed) {
					return true
				}
				return false
			}
		}

		computeMetrics()
	}

	private func recomputeHierarchy() {
		if companies.isEmpty {
			companyNodes = []
		} else {
			let nodes = companies.map { company -> CompanyNode in
				let relatedTeams = teams.filter { $0.companyId == company.id }
				let headcount = relatedTeams.reduce(0) { partial, team in
					partial + team.memberCount
				}
				return CompanyNode(company: company, teams: relatedTeams, memberCount: headcount)
			}

			companyNodes = nodes.sorted { lhs, rhs in
				lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
			}
		}

		orphanTeams = teams.filter { $0.companyId == nil }
	}

	private func computeMetrics() {
		let total = users.count
		let clockedIn = userStatuses.values.filter { $0.isClockedIn }.count
		let activeProjects = Set(userStatuses.values.compactMap { $0.isClockedIn ? $0.projectId : nil }).count
		let companyCount = companies.count
		let teamCount = teams.count

		metrics = Metrics(
			totalPeople: total,
			clockedInPeople: clockedIn,
			activeProjects: activeProjects,
			companyCount: companyCount,
			teamCount: teamCount
		)
	}

	private func bindCompanyManager() {
		companyManager.$companies
			.receive(on: DispatchQueue.main)
			.sink { [weak self] companies in
				guard let self else { return }
				self.companies = companies
				self.applyFilters()
				self.recomputeHierarchy()
			}
			.store(in: &cancellables)
	}

	private func bindTeamManager() {
		teamManager.$teams
			.receive(on: DispatchQueue.main)
			.sink { [weak self] teams in
				guard let self else { return }
				self.teams = teams
				self.applyFilters()
				self.recomputeHierarchy()
			}
			.store(in: &cancellables)

		teamManager.$teamMembers
			.receive(on: DispatchQueue.main)
			.sink { [weak self] mapping in
				self?.teamMembersByTeam = mapping
			}
			.store(in: &cancellables)
	}
}


