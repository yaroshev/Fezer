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
    
    private let projectService = ProjectSupabaseService.shared
    
    private init() {}
    
    // MARK: - Public Methods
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
        if searchText.isEmpty {
            return projects
        }
        
        return projects.filter { project in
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