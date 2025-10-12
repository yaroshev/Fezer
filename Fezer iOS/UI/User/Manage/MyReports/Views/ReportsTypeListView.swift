import SwiftUI

struct ReportsTypeListView: View {
    let type: ReportType
    @StateObject private var viewModel: ReportsTypeListViewModel

    init(type: ReportType) {
        self.type = type
        _viewModel = StateObject(wrappedValue: ReportsTypeListViewModel(type: type))
    }

    // Explicit optional Date bindings to satisfy DatePicker
    private var startDateBinding: Binding<Date> {
        Binding<Date>(
            get: { viewModel.filters.startDate ?? Date() },
            set: { viewModel.filters.startDate = $0 }
        )
    }

    private var endDateBinding: Binding<Date> {
        Binding<Date>(
            get: { viewModel.filters.endDate ?? Date() },
            set: { viewModel.filters.endDate = $0 }
        )
    }

    var body: some View {
        content
            .navigationTitle(type.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { filterToolbar }
            .searchable(text: $viewModel.searchText, prompt: "Search by name, project, author")
            .onChange(of: viewModel.searchText) { _ in Task { await viewModel.load() } }
            .onChange(of: viewModel.filters) { _ in Task { await viewModel.load() } }
            .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.reports.isEmpty {
            emptyState
        } else {
            reportsList
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No \(type.displayName) Reports",
            systemImage: "tray",
            description: Text("Reports you submit in Reports Mode will appear here.")
        )
    }

    private var reportsList: some View {
        List {
            ForEach(viewModel.reports) { report in
                NavigationLink(destination: ReportDetailView(report: report)) {
                    ReportRow(report: report)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    @ToolbarContentBuilder
    private var filterToolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            FilterMenu(
                filters: $viewModel.filters,
                startDate: startDateBinding,
                endDate: endDateBinding
            )
        }
    }
}

private struct ReportRow: View {
    let report: SubmittedReport

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray5))
                .frame(width: 44, height: 44)
                .overlay(Image(systemName: "doc.text").foregroundColor(.secondary))

            VStack(alignment: .leading, spacing: 4) {
                Text(report.title)
                    .font(.headline)
                HStack(spacing: 8) {
                    if let project = report.projectName { Label(project, systemImage: "building.2") }
                    Label(report.type.displayName, systemImage: "tag")
                    Text(report.createdAt, style: .date)
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundColor(.secondary)
        }
    }
}

private struct FilterMenu: View {
    @Binding var filters: ReportFilters
    @State private var showFilters = false
    let startDate: Binding<Date>
    let endDate: Binding<Date>

    var body: some View {
        Menu {
            Button(action: { showFilters = true }) { Label("Filters", systemImage: "line.3.horizontal.decrease.circle") }
            Button(role: .destructive, action: { filters = ReportFilters() }) { Label("Clear Filters", systemImage: "xmark.circle") }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
        }
        .sheet(isPresented: $showFilters) {
            NavigationView {
                Form {
                    Section(header: Text("Project")) {
                        Text("Project picker will be populated once DB is connected")
                            .foregroundColor(.secondary)
                    }
                    Section(header: Text("Date Range")) {
                        DatePicker("From", selection: startDate, displayedComponents: .date)
                        DatePicker("To", selection: endDate, displayedComponents: .date)
                    }
                    Section(header: Text("Submitted By")) {
                        Text("User picker will be populated once DB is connected")
                            .foregroundColor(.secondary)
                    }
                    Section(header: Text("Client")) {
                        Text("Client picker will be populated once DB is connected")
                            .foregroundColor(.secondary)
                    }
                }
                .navigationTitle("Filters")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showFilters = false } } }
            }
        }
    }
}

