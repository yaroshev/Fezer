import SwiftUI

struct ProjectTeamsSheet: View {
    let project: Project
    @StateObject private var viewModel: ProjectTeamsOverviewViewModel
    @State private var selectedType: TeamType = .active
    @State private var showingAssignTeam = false

    private let teamManager = TeamManager.shared

    enum TeamType: String, CaseIterable {
        case total = "Total"
        case active = "Active"
        case scheduled = "Scheduled"

        var icon: String {
            switch self {
            case .total: return "person.3"
            case .active: return "star.fill"
            case .scheduled: return "calendar"
            }
        }
    }

    init(project: Project) {
        self.project = project
        _viewModel = StateObject(wrappedValue: ProjectTeamsOverviewViewModel(projectId: project.id))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                typeSwitcher
                Divider()
                if viewModel.isLoading { loadingView } else { content }
            }
            .navigationTitle("Teams (\(viewModel.totalTeamsCount))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingAssignTeam = true } label: { Image(systemName: "plus") }
                        .disabled(teamManager.teams.isEmpty)
                }
            }
            .sheet(isPresented: $showingAssignTeam) { AssignTeamSheet(project: project) { Task { await viewModel.refreshTeamsData() } } }
            .task { await viewModel.loadTeamsData() }
            .refreshable { await viewModel.refreshTeamsData() }
        }
    }

    private var typeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(TeamType.allCases, id: \.self) { type in
                Button(action: { withAnimation { selectedType = type } }) {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: type.icon).font(.system(size: 14, weight: .medium))
                            Text(type.rawValue).font(.system(size: 15, weight: .medium))
                        }
                        .foregroundColor(selectedType == type ? .blue : .secondary)
                        Rectangle().fill(selectedType == type ? Color.blue : Color.clear).frame(height: 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
        }
        .padding(.horizontal, 20)
        .background(Color(.systemGroupedBackground))
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.2).tint(.blue)
            Text("Loading teams...").font(.headline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        Group {
            if viewModel.assignments.isEmpty {
                emptyStateView
            } else {
                teamsListView
            }
        }
    }

    private var teamsListView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(currentTeams()) { assignment in
                    teamRow(for: assignment)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
    }

    private func currentTeams() -> [ProjectTeamAssignment] {
        switch selectedType {
        case .total: return viewModel.assignments
        case .active: return viewModel.activeTeams
        case .scheduled: return viewModel.scheduledTeams
        }
    }

    private func teamRow(for assignment: ProjectTeamAssignment) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.green)
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "person.3").foregroundColor(.white))
            VStack(alignment: .leading, spacing: 4) {
                Text(assignment.teamName ?? teamManager.getTeam(by: assignment.teamId)?.name ?? "Team")
                    .font(.subheadline).fontWeight(.medium)
                Text("Assigned " + assignment.assignedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "tray").font(.system(size: 48)).foregroundColor(.blue.opacity(0.6))
            Text("No teams assigned").font(.title3).fontWeight(.semibold)
            VStack(spacing: 12) {
                Button("Create Team") { Task { await createTeamAndAssign() } }
                    .buttonStyle(.borderedProminent)
                if !teamManager.teams.isEmpty {
                    Button("Assign Existing Team") { showingAssignTeam = true }
                        .buttonStyle(.bordered)
                } else {
                    Text("No teams exist yet. Create one first.")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Helpers
private extension ProjectTeamsSheet {
    func createTeamAndAssign() async {
        let companies = (try? await CompanySupabaseService.shared.fetchCompanies()) ?? []
        guard companies.count == 1, let companyId = companies.first?.id else { return }
        guard let team = await teamManager.createTeamInstant(companyId: companyId) else { return }
        let _ = await teamManager.assignTeamToProject(teamId: team.id, projectId: project.id)
        await viewModel.refreshTeamsData()
    }
}

// MARK: - Assign Team Sheet
fileprivate struct AssignTeamSheet: View {
    @Environment(\.dismiss) private var dismiss
    let project: Project
    let onAssigned: () -> Void
    @StateObject private var teamManager = TeamManager.shared

    var body: some View {
        NavigationView {
            List(teamManager.teams) { team in
                Button(action: {
                    Task {
                        let _ = await teamManager.assignTeamToProject(teamId: team.id, projectId: project.id)
                        await MainActor.run { onAssigned(); dismiss() }
                    }
                }) {
                    HStack {
                        Text(team.name)
                        Spacer()
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Assign Team")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } } }
            .task { await teamManager.loadTeams() }
        }
    }
} 