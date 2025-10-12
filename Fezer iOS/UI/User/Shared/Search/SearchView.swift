import SwiftUI

struct SearchView: View {
    let user: User
    @Environment(\.dismiss) private var dismiss
    @State private var selectedResult: SearchResult?

    var body: some View {
        NavigationView {
            ParticleGlobeView { result in
                selectedResult = result
                handleSearchResult(result)
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func handleSearchResult(_ result: SearchResult) {
        // Handle different types of search results
        switch result.type {
        case .project:
            // Navigate to project details
            print("Navigate to project: \(result.title)")
        case .task:
            // Navigate to task details
            print("Navigate to task: \(result.title)")
        case .team:
            // Navigate to team details
            print("Navigate to team: \(result.title)")
        case .tool:
            // Navigate to tool details
            print("Navigate to tool: \(result.title)")
        case .supply:
            // Navigate to supply details
            print("Navigate to supply: \(result.title)")
        case .report:
            // Navigate to report details
            print("Navigate to report: \(result.title)")
        case .user:
            // Navigate to user profile
            print("Navigate to user: \(result.title)")
        }
        
        // Dismiss search after selection
        dismiss()
    }
}

struct SearchView_Previews: PreviewProvider {
    static var previews: some View {
        SearchView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        ))
    }
}


