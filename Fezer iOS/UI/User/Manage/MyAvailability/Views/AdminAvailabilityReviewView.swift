import SwiftUI

struct AdminAvailabilityReviewView: View {
    @StateObject private var viewModel = AdminAvailabilityViewModel()
    @State private var searchText = ""
    @State private var showSettings = false
    
    var body: some View {
        NavigationView {
            Group {
                if viewModel.loading {
                    ProgressView()
                } else {
                    List(filteredUsers) { user in
                        NavigationLink(destination: MyAvailabilityView(user: user)) {
                            AvailabilityProgressRow(user: user, summary: viewModel.summaryText(for: user))
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("Team Availability")
            .searchable(text: $searchText)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showSettings = true }) { Image(systemName: "gear") }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Refresh") { Task { await viewModel.load() } }
                }
            }
            .sheet(isPresented: $showSettings) { AdminAvailabilitySettingsView() }
            .onAppear {
                Task { await viewModel.load() }
            }
            .alert(isPresented: .constant(viewModel.errorMessage != nil)) {
                Alert(title: Text("Error"), message: Text(viewModel.errorMessage ?? "Unknown"), dismissButton: .default(Text("OK")))
            }
        }
    }
    
    private var filteredUsers: [User] {
        var users = viewModel.users
        if !searchText.isEmpty {
            users = users.filter { $0.displayName.lowercased().contains(searchText.lowercased()) }
        }
        return users.sorted { viewModel.summaryText(for: $0) < viewModel.summaryText(for: $1) }
    }
} 