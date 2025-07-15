import SwiftUI

struct MyTeamsView: View {
    @StateObject private var teamManager = TeamManager.shared
    @State private var showingCreateTeam = false
    @State private var showingDeleteAlert = false
    @State private var teamToDelete: Team? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            // Search and filter section
            searchSection
            
            // Teams list
            teamsList
        }
        .navigationTitle("My Teams")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingCreateTeam = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.green)
                        .font(.title2)
                }
            }
        }
        // Removed refreshable here – it’s attached directly to the List so that
        // iOS can recognize the pull-to-refresh gesture within the scroll view.
        // Load teams the first time the view is shown and refresh every time it becomes
        // active again. This prevents stale data without requiring a full app relaunch.
        .onAppear {
            Task {
                if teamManager.teams.isEmpty {
                    await teamManager.loadTeams()
                } else {
                    await teamManager.refreshTeams()
                }
            }
        }
        .sheet(isPresented: $showingCreateTeam) {
            CreateTeamView()
        }
        .alert("Delete Team", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Deactivate", role: .destructive) {
                if let team = teamToDelete {
                    Task {
                        await teamManager.deleteTeam(id: team.id)
                    }
                }
            }
        } message: {
            Text("Are you sure you want to deactivate this team? It will no longer be available for project assignments.")
        }
        .alert("Error", isPresented: $teamManager.showingError) {
            Button("OK") {
                teamManager.clearError()
            }
        } message: {
            Text(teamManager.errorMessage ?? "An unknown error occurred")
        }
    }
    
    // MARK: - Search Section
    private var searchSection: some View {
        VStack(spacing: 8) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.subheadline)
                
                TextField("Search teams...", text: $teamManager.searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                    .onChange(of: teamManager.searchText) {
                        Task {
                            await teamManager.searchTeams()
                        }
                    }
                
                if !teamManager.searchText.isEmpty {
                    Button {
                        teamManager.searchText = ""
                        Task {
                            await teamManager.loadTeams()
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
            // Filter toggle
            if teamManager.inactiveTeamsCount > 0 {
                HStack {
                    Toggle("Include Inactive", isOn: $teamManager.includeInactive)
                        .onChange(of: teamManager.includeInactive) {
                            Task {
                                if teamManager.searchText.isEmpty {
                                    await teamManager.loadTeams()
                                } else {
                                    await teamManager.searchTeams()
                                }
                            }
                        }
                    Spacer()
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 4)
    }
    
    // MARK: - Teams List
    private var teamsList: some View {
        Group {
            if teamManager.isLoading {
                ProgressView("Loading teams...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if teamManager.filteredTeams.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(teamManager.filteredTeams) { team in
                        NavigationLink(destination: TeamDetailView(team: team)) {
                            TeamRowView(
                                team: team,
                                onTap: nil, // No tap action needed with NavigationLink
                                onToggleStatus: {
                                    Task {
                                        await teamManager.toggleTeamStatus(id: team.id)
                                    }
                                },
                                onDelete: {
                                    teamToDelete = team
                                    showingDeleteAlert = true
                                }
                            )
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                }
                .listStyle(PlainListStyle())
                .refreshable {
                    await teamManager.refreshTeams()
                }
            }
        }
    }
    
    // MARK: - Empty State
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.3")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            
            Text("No Teams")
                .font(.headline)
                .foregroundColor(.primary)
            
            Text(teamManager.searchText.isEmpty ? 
                 "Create your first team" : 
                 "No teams match your search")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            if teamManager.searchText.isEmpty {
                Button {
                    showingCreateTeam = true
                } label: {
                    Text("Create Team")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .cornerRadius(8)
                }
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    MyTeamsView()
} 