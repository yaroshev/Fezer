import SwiftUI

// MARK: - NOTE
// This file has been updated to surface the new `MockProgressReport` feature.
// A small card is displayed for each project (generated on the fly) and tapping
// it opens the fully-featured `MockReportDetailView`.
/// Displays a list of all projects with their most recent progress report.
/// Tapping a project row expands it to reveal the latest report details.
struct ProjectReportsView: View {
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var mockProvider = MockProgressReportProvider.shared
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
                    // Display mock progress-report card if available, else fallback message
                    if let report = mockProvider.reports(for: project).first {
                        NavigationLink(destination: MockReportDetailView(report: report)) {
                            MockReportCard(report: report)
                        }
                        .buttonStyle(PlainButtonStyle())
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("No reports available yet.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 8)
                    }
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
            // Boot-strap mock reports once projects have been loaded.
            mockProvider.bootstrapIfNeeded(with: projectManager.projects)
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