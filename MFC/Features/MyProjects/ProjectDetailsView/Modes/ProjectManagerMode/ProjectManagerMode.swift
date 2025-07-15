import SwiftUI

struct ProjectManagerModeView: View {
    let project: Project
    var body: some View {
        VStack {
            Text("Project Manager Mode")
                .font(.title)
                .padding()
            Text("Project: \(project.name)")
                .font(.headline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
