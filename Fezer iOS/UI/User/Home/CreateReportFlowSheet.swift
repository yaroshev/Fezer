import SwiftUI

/// Wrapper to create a report from Home by first selecting a project,
/// then presenting the existing CreateNewReportSheet which expects
/// a ProjectDetailsViewModel in the environment.
struct CreateReportFlowSheet: View {
    @Environment(
        \.dismiss
    ) private var dismiss
    @State private var selectedProject: Project? = nil
    @State private var proceed = false

    var body: some View {
        NavigationView {
            Group {
                if proceed, let project = selectedProject {
                    // Provide the required environment objects for the report sheet
                    let modeManager = ModeManager()
                    let detailsVM = ProjectDetailsViewModel(project: project, modeManager: modeManager)
                    CreateNewReportSheet(
                        projectId: project.id,
                        repository: LocalDraftStore.shared
                    ) { _ in
                        dismiss()
                    }
                    .environmentObject(detailsVM)
                } else {
                    SelectProjectView(selectedProject: Binding(
                        get: { selectedProject },
                        set: { selectedProject = $0 }
                    )) {
                        withAnimation { proceed = true }
                    }
                    .navigationTitle("Create Report")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
    }
}

struct CreateReportFlowSheet_Previews: PreviewProvider {
    static var previews: some View {
        CreateReportFlowSheet()
    }
}


