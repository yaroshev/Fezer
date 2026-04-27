import Foundation
import SwiftUI

@MainActor
class ProjectManager: ObservableObject {
    static let shared = ProjectManager()

    @Published var projects: [Project] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingError = false
    @Published var searchText = ""
    @Published var includeInactive = false
    @Published var filterStatus: ProjectStatusFilter = .all
    @Published var showOnlyUnassigned: Bool = false
    @Published var selectedLocation: String? = nil
    @Published var selectedLocations: Set<String> = []

    private let store = Store.shared

    /// When set, `projects` was last loaded for this org only (embedded map / umbrella). Other code can call `loadAllProjects()` to reset.
    private(set) var listLoadScopeOrgId: UUID?

    private init() {}

    // MARK: - Public Methods

    /// Return project if already cached, otherwise fetch from Store and cache it.
    func getOrFetchProject(by id: UUID) async -> Project? {
        if let existing = projects.first(where: { $0.id == id }) {
            return existing
        }
        return await refreshProjectFromStore(id: id)
    }

    /// Always loads the latest project row from `api.object` and replaces or appends it in `projects`.
    func refreshProjectFromStore(id: UUID) async -> Project? {
        do {
            guard let obj = try await store.object(id: id), obj.isProject else { return nil }
            let name = await managerDisplayName(obj.managerId)
            guard let fetched = Project(obj: obj, managerName: name) else { return nil }
            if let idx = projects.firstIndex(where: { $0.id == id }) {
                projects[idx] = fetched
            } else {
                projects.append(fetched)
            }
            return fetched
        } catch {
            return nil
        }
    }

    /// Loads all projects the store returns (not org-scoped). Clears umbrella list scope.
    func loadAllProjects() async {
        isLoading = true
        errorMessage = nil
        listLoadScopeOrgId = nil

        do {
            let objs = try await store.projects(limit: 500, includeArchived: includeInactive)
            projects = await Self.projectsFromObjects(objs, store: store)
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }

        isLoading = false
    }

    /// Loads projects for one org (active company or personal umbrella); matches map scope.
    func loadProjectsUmbrella(orgId: UUID) async {
        isLoading = true
        errorMessage = nil
        listLoadScopeOrgId = orgId

        do {
            let objs = try await store.projects(orgId: orgId, includeArchived: includeInactive, limit: 500)
            projects = await Self.projectsFromObjects(objs, store: store)
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }

        isLoading = false
    }

    /// Legacy entry: full unscoped list (e.g. settings / project details empty state).
    func loadProjects() async {
        await loadAllProjects()
    }

    /// Reloads using the same scope as the last full list fetch (umbrella vs all).
    func reloadListAfterMutation() async {
        if let org = listLoadScopeOrgId {
            await loadProjectsUmbrella(orgId: org)
        } else {
            await loadAllProjects()
        }
    }

    func searchProjects() async {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            await reloadListAfterMutation()
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            var objs = try await store.searchProjects(query: trimmed, includeArchived: includeInactive, limit: 200)
            if let scope = listLoadScopeOrgId {
                objs = objs.filter { $0.orgId == scope }
            }
            projects = await Self.projectsFromObjects(objs, store: store)
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }

        isLoading = false
    }

    func createProject(_ project: Project) async -> Bool {
        isLoading = true
        errorMessage = nil

        guard let userId = AuthManager.shared.currentUser?.id else {
            errorMessage = "You must be signed in to create a project."
            showingError = true
            isLoading = false
            return false
        }

        do {
            let orgId: UUID
            if let c = project.companyId {
                orgId = c
            } else {
                orgId = try await store.ensurePersonalOrgId()
            }
            _ = try await store.createProject(
                id: project.id,
                name: project.name,
                orgId: orgId,
                description: project.description,
                location: project.location,
                managerId: project.assignedManagerId,
                createdBy: userId,
                isActive: project.isActive
            )
            await reloadListAfterMutation()
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }

    func updateProject(_ project: Project) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            guard let obj = try await store.object(id: project.id), obj.isProject else {
                errorMessage = "Project not found."
                showingError = true
                isLoading = false
                return false
            }
            let orgId: UUID
            if let c = project.companyId {
                orgId = c
            } else {
                orgId = try await store.ensurePersonalOrgId()
            }
            let updated = project.applying(to: obj, orgId: orgId)
            try await store.update(updated)
            await reloadListAfterMutation()
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }

    func deleteProject(id: UUID, hardDelete: Bool = false) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            if hardDelete {
                try await store.delete(objectId: id)
            } else {
                guard var obj = try await store.object(id: id), obj.isProject else {
                    errorMessage = "Project not found."
                    showingError = true
                    isLoading = false
                    return false
                }
                obj.status = V2ObjectStatus.archived.rawValue
                obj.updatedAt = Date()
                try await store.update(obj)
            }
            await reloadListAfterMutation()
            return true
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
            isLoading = false
            return false
        }
    }

    func toggleProjectStatus(id: UUID) async -> Bool {
        guard let projectIndex = projects.firstIndex(where: { $0.id == id }) else {
            errorMessage = "Project not found"
            showingError = true
            return false
        }

        var project = projects[projectIndex]
        project.isActive.toggle()

        return await updateProject(project)
    }

    func refreshProjects() async {
        await reloadListAfterMutation()
    }

    // MARK: - Computed Properties

    var filteredProjects: [Project] {
        var result = projects
        switch filterStatus {
        case .all:
            break
        case .activeOnly:
            result = result.filter(\.isActive)
        case .inactiveOnly:
            result = result.filter { !$0.isActive }
        }
        if showOnlyUnassigned {
            result = result.filter { $0.assignedManagerId == nil }
        }
        if !selectedLocations.isEmpty {
            result = result.filter { project in
                guard let loc = project.location else { return false }
                return selectedLocations.contains(loc)
            }
        } else if let location = selectedLocation, !location.isEmpty {
            result = result.filter { $0.location == location }
        }
        guard !searchText.isEmpty else { return result }
        return result.filter { project in
            project.name.localizedCaseInsensitiveContains(searchText) ||
            project.location?.localizedCaseInsensitiveContains(searchText) == true ||
            project.description?.localizedCaseInsensitiveContains(searchText) == true
        }
    }

    var activeProjectsCount: Int {
        projects.filter(\.isActive).count
    }

    var inactiveProjectsCount: Int {
        projects.filter { !$0.isActive }.count
    }

    // MARK: - Helper Methods

    func clearError() {
        errorMessage = nil
        showingError = false
    }

    func getProject(by id: UUID) -> Project? {
        projects.first { $0.id == id }
    }

    // MARK: - Private

    private func managerDisplayName(_ id: UUID?) async -> String? {
        guard let id else { return nil }
        guard let user = try? await store.lookupUser(id) else { return nil }
        let full = [user.firstName, user.lastName].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return full.isEmpty ? nil : full
    }

    private static func projectsFromObjects(_ objs: [Obj], store: Store) async -> [Project] {
        let ids = Set(objs.compactMap(\.managerId))
        var names: [UUID: String] = [:]
        await withTaskGroup(of: (UUID, String?).self) { group in
            for mid in ids {
                group.addTask {
                    guard let user = try? await store.lookupUser(mid) else { return (mid, nil) }
                    let full = [user.firstName, user.lastName].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
                    return (mid, full.isEmpty ? nil : full)
                }
            }
            for await (mid, name) in group {
                if let name { names[mid] = name }
            }
        }
        return objs.compactMap { obj in
            Project(obj: obj, managerName: obj.managerId.flatMap { names[$0] })
        }
    }
}

// MARK: - Filter Types

enum ProjectStatusFilter: String, CaseIterable, Identifiable {
    case all
    case activeOnly
    case inactiveOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .activeOnly: return "Active"
        case .inactiveOnly: return "Inactive"
        }
    }
}
