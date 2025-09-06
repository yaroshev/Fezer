import SwiftUI

struct SelectProjectView: View {
    @Binding var selectedProject: Project?
    let onNext: () -> Void
    
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @State private var projects: [Project] = []
    @State private var isLoading = true
    @State private var searchText = ""
    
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
    
    var body: some View {
        VStack(spacing: 16) {
            // Header
            VStack(spacing: 8) {
                Text("Select Project")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Choose your project or jobsite")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 20)
            
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)
                
                TextField("Search projects...", text: $searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.systemGray6))
            .cornerRadius(12)
            .padding(.horizontal, 20)
            
            // Projects List
            if isLoading {
                Spacer()
                ProgressView()
                    .scaleEffect(1.2)
                Text("Loading projects...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            } else if filteredProjects.isEmpty {
                Spacer()
                VStack(spacing: 16) {
                    Image(systemName: searchText.isEmpty ? "exclamationmark.triangle" : "magnifyingglass")
                        .font(.system(size: 50))
                        .foregroundColor(.orange)
                    
                    Text(searchText.isEmpty ? "No Projects Available" : "No Projects Found")
                        .font(.headline)
                    
                    Text(searchText.isEmpty ? "Please contact your administrator to set up projects" : "Try a different search term")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(filteredProjects) { project in
                            ProjectCard(
                                project: project,
                                isSelected: selectedProject?.id == project.id,
                                onTap: {
                                    selectedProject = project
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                }
                
                // Continue Button
                Button(action: onNext) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(selectedProject != nil ? Color.blue : Color.gray)
                        .cornerRadius(16)
                }
                .disabled(selectedProject == nil)
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            loadProjects()
        }
    }
    
    private func loadProjects() {
        Task {
            projects = await clockInOutManager.fetchProjects()
            isLoading = false
        }
    }
}

struct ProjectCard: View {
    let project: Project
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Project Icon
                Image(systemName: "building.2")
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .blue)
                    .frame(width: 50, height: 50)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.blue : Color.blue.opacity(0.1))
                    )
                
                // Project Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.displayName)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)
                        .multilineTextAlignment(.leading)
                    
                    if let description = project.description {
                        Text(description)
                            .font(.subheadline)
                            .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                            .lineLimit(2)
                    }
                    
                    HStack {
                        Image(systemName: "location")
                            .font(.caption)
                        Text(project.displayLocation)
                            .font(.caption)
                    }
                    .foregroundColor(isSelected ? .white.opacity(0.7) : .secondary)
                }
                
                Spacer()
                
                // Selection Indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .gray)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.blue : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SelectProjectView_Previews: PreviewProvider {
    static var previews: some View {
        SelectProjectView(selectedProject: .constant(nil)) { }
    }
} 