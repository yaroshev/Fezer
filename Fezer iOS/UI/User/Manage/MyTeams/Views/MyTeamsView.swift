import SwiftUI

struct MyTeamsView: View {
    let currentUser: User
    @ObservedObject var viewModel: PeopleDashboardViewModel

    @State private var selectedTeam: Team?
    @State private var teamToDelete: Team?
    @State private var showDeleteAlert = false

    private let teamManager = TeamManager.shared

    init(currentUser: User, viewModel: PeopleDashboardViewModel) {
        self.currentUser = currentUser
        self._viewModel = ObservedObject(wrappedValue: viewModel)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if viewModel.isLoading && viewModel.filteredTeams.isEmpty {
                loadingState
            } else if viewModel.filteredTeams.isEmpty {
                emptyState
            } else {
                teamsList
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.filteredTeams.count)
        .navigationDestination(item: $selectedTeam) { team in
            TeamDetailView(team: team)
        }
        .alert("Delete Team", isPresented: $showDeleteAlert, presenting: teamToDelete) { team in
            Button("Delete", role: .destructive) {
                Task {
                    _ = await teamManager.deleteTeam(id: team.id)
                    await viewModel.refresh()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: { team in
            Text("Deleting \(team.name) removes the team and its assignments. Continue?")
        }
    }

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView("Loading teams…")
            Text("Pull down to refresh if it takes too long.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.3.sequence.fill")
                .font(.system(size: 54))
                .foregroundColor(.secondary)

            Text(viewModel.searchText.isEmpty ? "No teams yet" : "No teams match your search")
                .font(.headline)

            Text(viewModel.searchText.isEmpty ?
                 "Stand up your first squad to kick off work coordination." :
                 "Try a different search term or clear the filter.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .padding(.horizontal, 24)
    }

    private var teamsList: some View {
        LazyVStack(spacing: 14) {
            ForEach(viewModel.filteredTeams) { team in
                teamCard(team)
            }
        }
    }

    private func summaryRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.secondary)
                .font(.caption.weight(.semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.body)
            }
            Spacer()
        }
    }

    private func teamCard(_ team: Team) -> some View {
        let members = viewModel.teamMembers(for: team.id)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(team.name)
                        .font(.headline)
                    HStack(spacing: 12) {
                        Label("\(team.memberCount) positions", systemImage: "person.3")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        if let companyName = team.companyName {
                            Label(companyName, systemImage: "building.2")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                Spacer()
                Menu {
                    Button {
                        selectedTeam = team
                    } label: {
                        Label("Manage Team", systemImage: "square.and.pencil")
                    }
                    Button(role: .destructive) {
                        teamToDelete = team
                        showDeleteAlert = true
                    } label: {
                        Label("Delete Team", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
            }

            if let description = team.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            summaryRow(icon: "person.3.fill", title: "Positions", value: members.isEmpty ? "None" : "\(members.count)")

            if let firstMember = members.first {
                Text("Point of contact: \(firstMember.displayName)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    selectedTeam = team
                } label: {
                    Label("Open", systemImage: "arrow.up.right")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)

                Button(role: .destructive) {
                    teamToDelete = team
                    showDeleteAlert = true
                } label: {
                    Image(systemName: "trash")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .cardStyle()
    }
}

private extension View {
    func cardStyle() -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 6)
    }
}