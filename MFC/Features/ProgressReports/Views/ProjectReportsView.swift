import SwiftUI

/// Displays a list of all projects with their most recent progress report.
/// Tapping a project row expands it to reveal the latest report details.
struct ProjectReportsView: View {
    @StateObject private var projectManager = ProjectManager.shared
    @State private var expandedProjects: Set<UUID> = []
    
    var body: some View {
        List {
            ForEach(projectManager.projects) { project in
                DisclosureGroup(
                    isExpanded: Binding(
                        get: { expandedProjects.contains(project.id) },
                        set: { newValue in
                            if newValue {
                                expandedProjects.insert(project.id)
                            } else {
                                expandedProjects.remove(project.id)
                            }
                        }
                    )
                ) {
                    // Placeholder content for latest report
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Latest Report")
                            .font(.headline)
                        Text("No reports available yet.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)
                } label: {
                    Text(project.name)
                        .font(.body)
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Project Reports")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Load projects on first appearance if not already loaded
            if projectManager.projects.isEmpty {
                await projectManager.loadProjects()
            }
        }
        .refreshable {
            await projectManager.loadProjects()
        }
    }
}

#if DEBUG
#Preview {
    NavigationView {
        ProjectReportsView()
    }
}
#endif 