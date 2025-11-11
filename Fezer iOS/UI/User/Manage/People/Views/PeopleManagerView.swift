import SwiftUI

struct PeopleManagerView: View {
    let currentUser: User
    @ObservedObject var viewModel: PeopleDashboardViewModel

    @State private var showingAddSheet = false
    @State private var profileSelection: User?
    @State private var managementSelection: User?

    init(currentUser: User, viewModel: PeopleDashboardViewModel) {
        self.currentUser = currentUser
        self._viewModel = ObservedObject(wrappedValue: viewModel)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if viewModel.isLoading && viewModel.filteredUsers.isEmpty {
                loadingState
            } else if viewModel.filteredUsers.isEmpty {
                emptyState
            } else {
                peopleList
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.filteredUsers.count)
        .onReceive(NotificationCenter.default.publisher(for: Foundation.Notification.Name.peopleHubAddUserRequested)) { _ in
            showingAddSheet = true
        }
        .sheet(isPresented: $showingAddSheet) {
            AddUserSheet(currentUser: currentUser) {
                Task { await viewModel.refresh() }
            }
        }
        .navigationDestination(item: $profileSelection) { user in
            ProfileView(user: user)
        }
        .navigationDestination(item: $managementSelection) { user in
            PersonManagementView(
                currentUser: currentUser,
                user: user,
                viewModel: viewModel
            )
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .blue))
            Text("Pulling crew positions…")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "briefcase.fill")
                .font(.system(size: 56))
                .foregroundColor(.secondary)

            Text(viewModel.searchText.isEmpty ? "No positions yet" : "No matches")
                .font(.headline)

            Text(viewModel.searchText.isEmpty ?
                 "Capture roles here so the field always knows who’s on point." :
                 "Adjust the search to find the position you need.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button {
                if viewModel.searchText.isEmpty {
                    showingAddSheet = true
                } else {
                    viewModel.clearSearch()
                }
            } label: {
                Label(
                    viewModel.searchText.isEmpty ? "Add position" : "Clear search",
                    systemImage: viewModel.searchText.isEmpty ? "briefcase.fill" : "xmark.circle.fill"
                )
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .padding(.top, 32)
        .padding(.bottom, 48)
    }

    private var peopleList: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(viewModel.filteredUsers) { user in
                PeoplePersonCard(
                    user: user,
                    status: viewModel.status(for: user.id),
                    teams: viewModel.teams(for: user.id),
                    company: viewModel.company(for: user)
                ) {
                    profileSelection = user
                } onCardTap: {
                    managementSelection = user
                }
            }
        }
        .padding(.vertical, 4)
    }
}
