import SwiftUI

struct PeopleHubView: View {
    let currentUser: User

    @StateObject private var viewModel: PeopleDashboardViewModel
    @State private var showingCreateCompany = false
    @State private var newCompanyName = ""
    @State private var showingCreateTeam = false

    init(currentUser: User) {
        self.currentUser = currentUser
        _viewModel = StateObject(wrappedValue: PeopleDashboardViewModel.shared)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                overviewHeader
                summaryCard
                essentialActions
                searchField
                segmentPicker
                segmentContent
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        .navigationTitle(viewModel.selectedSegment.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { addToolbarAction }
        .refreshable { await viewModel.refresh() }
        .task { await viewModel.load() }
        .sheet(isPresented: $showingCreateCompany) {
            CreateCompanySheet(newName: $newCompanyName) { name in
                Task {
                    _ = await CompanyManager.shared.create(name: name)
                    newCompanyName = ""
                    await viewModel.refresh()
                }
            }
        }
        .sheet(isPresented: $showingCreateTeam, onDismiss: {
            Task { await viewModel.refresh() }
        }) {
            CreateTeamView()
        }
        .onReceive(NotificationCenter.default.publisher(for: Foundation.Notification.Name.peopleHubAddUserRequested)) { _ in
            viewModel.selectedSegment = .people
        }
        .overlay(loadingOverlay)
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.clearError() } }
        )) {
            Button("OK") {
                viewModel.clearError()
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var overviewHeader: some View {
        HStack(alignment: .lastTextBaseline) {
            Text("People")
                .font(.title2)
                .fontWeight(.semibold)
            Spacer()
            if let lastUpdated = viewModel.lastUpdated {
                Text("Updated \(RelativeDateTimeFormatter().localizedString(for: lastUpdated, relativeTo: Date()))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total positions")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(viewModel.metrics.totalPeople)")
                        .font(.title2)
                        .fontWeight(.semibold)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("On shift now")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(viewModel.metrics.clockedInPeople)")
                        .font(.title2)
                        .fontWeight(.semibold)
                }
            }
            if viewModel.metrics.activeProjects > 0 {
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: "hammer.fill")
                        .foregroundColor(.secondary)
                    Text("\(viewModel.metrics.activeProjects) active projects with people on shift")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var essentialActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                viewModel.selectedSegment = .people
                NotificationCenter.default.post(name: Foundation.Notification.Name.peopleHubAddUserRequested, object: nil)
            } label: {
                HStack {
                    Label("Add position", systemImage: "briefcase.fill")
                        .font(.callout.weight(.semibold))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(Color.accentColor)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            HStack(spacing: 12) {
                CompactActionButton(icon: "person.3.sequence.fill", label: "Team") {
                    viewModel.selectedSegment = .teams
                    showingCreateTeam = true
                }
                CompactActionButton(icon: "building.2.crop.circle", label: "Company") {
                    viewModel.selectedSegment = .companies
                    showingCreateCompany = true
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("Search people, teams, or companies", text: $viewModel.searchText)
                .textInputAutocapitalization(.none)
                .disableAutocorrection(true)
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }

    private var segmentPicker: some View {
        Picker("Section", selection: $viewModel.selectedSegment) {
            ForEach(PeopleDashboardViewModel.Segment.allCases) { segment in
                Text(segment.title).tag(segment)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var segmentContent: some View {
        switch viewModel.selectedSegment {
        case .companies:
            CompaniesManagerView(
                currentUser: currentUser,
                viewModel: viewModel
            )
            .id(PeopleDashboardViewModel.Segment.companies)
        case .teams:
            MyTeamsView(
                currentUser: currentUser,
                viewModel: viewModel
            )
            .id(PeopleDashboardViewModel.Segment.teams)
        case .people:
            PeopleManagerView(
                currentUser: currentUser,
                viewModel: viewModel
            )
            .id(PeopleDashboardViewModel.Segment.people)
        }
    }

    private var loadingOverlay: some View {
        Group {
            if viewModel.isLoading && viewModel.users.isEmpty && viewModel.companies.isEmpty && viewModel.teams.isEmpty {
                ZStack {
                    Color(.systemBackground).opacity(0.7)
                        .ignoresSafeArea()
                    ProgressView("Loading people…")
                        .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                        .font(.subheadline)
                }
            }
        }
    }

    private var addToolbarAction: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                switch viewModel.selectedSegment {
                case .companies:
                    showingCreateCompany = true
                case .teams:
                    showingCreateTeam = true
                case .people:
                    NotificationCenter.default.post(name: Foundation.Notification.Name.peopleHubAddUserRequested, object: nil)
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
            }
        }
    }

}

extension Foundation.Notification.Name {
    static let peopleHubAddUserRequested = Foundation.Notification.Name("peopleHub.addUserRequested")
    static let peopleHubQuickCreateTeamRequested = Foundation.Notification.Name("peopleHub.quickCreateTeamRequested")
}

private struct CompactActionButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.callout.weight(.semibold))
                Text(label)
                    .font(.callout.weight(.semibold))
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemBackground))
            .foregroundColor(.primary)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
