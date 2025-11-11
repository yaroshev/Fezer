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
    // Filters
    @Published var filterStatus: ProjectStatusFilter = .all
    @Published var showOnlyUnassigned: Bool = false
    @Published var selectedLocation: String? = nil
    @Published var selectedLocations: Set<String> = []
    
    private let projectService = ProjectSupabaseService.shared
    
    private init() {}
    
    // MARK: - Public Methods
    /// Return project if already cached, otherwise fetch from backend and cache it.
    func getOrFetchProject(by id: UUID) async -> Project? {
        if let existing = projects.first(where: { $0.id == id }) {
            return existing
        }
        do {
            if let fetched = try await projectService.fetchProject(id: id) {
                // Cache for subsequent lookups
                if !projects.contains(where: { $0.id == fetched.id }) {
                    projects.append(fetched)
                }
                return fetched
            }
        } catch {
            // Swallow and let caller fallback gracefully
        }
        return nil
    }
    func loadProjects() async {
        print("🔍 ProjectManager: Starting loadProjects")
        isLoading = true
        errorMessage = nil
        
        do {
            print("🔍 ProjectManager: Calling projectService.fetchProjects")
            let fetchedProjects = try await projectService.fetchProjects(includeInactive: includeInactive)
            print("✅ ProjectManager: Successfully fetched \(fetchedProjects.count) projects")
            projects = fetchedProjects
        } catch {
            print("❌ ProjectManager: Error loading projects: \(error)")
            print("❌ ProjectManager: Error type: \(type(of: error))")
            print("❌ ProjectManager: Error description: \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
        print("🔍 ProjectManager: Finished loadProjects. Final projects count: \(projects.count)")
    }
    
    func searchProjects() async {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            await loadProjects()
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let searchResults = try await projectService.searchProjects(
                query: searchText.trimmingCharacters(in: .whitespacesAndNewlines),
                includeInactive: includeInactive
            )
            projects = searchResults
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
        
        isLoading = false
    }
    
    func createProject(_ project: Project) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            try await projectService.createProject(project)
            await loadProjects() // Refresh the list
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
            try await projectService.updateProject(project)
            await loadProjects() // Refresh the list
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
                try await projectService.hardDeleteProject(id: id)
            } else {
                try await projectService.deleteProject(id: id)
            }
            await loadProjects() // Refresh the list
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
        await loadProjects()
    }
    
    // MARK: - Computed Properties
    var filteredProjects: [Project] {
        var result = projects
        // Apply status filter
        switch filterStatus {
        case .all:
            break
        case .activeOnly:
            result = result.filter { $0.isActive }
        case .inactiveOnly:
            result = result.filter { !$0.isActive }
        }
        // Apply assignment filter
        if showOnlyUnassigned {
            result = result.filter { $0.assignedManagerId == nil }
        }
        // Apply location filters
        if !selectedLocations.isEmpty {
            result = result.filter { project in
                guard let loc = project.location else { return false }
                return selectedLocations.contains(loc)
            }
        } else if let location = selectedLocation, !location.isEmpty {
            result = result.filter { $0.location == location }
        }
        // Apply search text filter last (against the locally filtered set)
        guard !searchText.isEmpty else { return result }
        return result.filter { project in
            project.name.localizedCaseInsensitiveContains(searchText) ||
            project.location?.localizedCaseInsensitiveContains(searchText) == true ||
            project.description?.localizedCaseInsensitiveContains(searchText) == true
        }
    }
    
    var activeProjectsCount: Int {
        projects.filter { $0.isActive }.count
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