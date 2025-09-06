import Foundation

@MainActor
final class ReportsTypeListViewModel: ObservableObject {
    @Published var reports: [SubmittedReport] = []
    @Published var searchText: String = ""
    @Published var filters = ReportFilters()

    let type: ReportType
    private let portIN: MyReportsPortIN

    init(type: ReportType, portIN: MyReportsPortIN = MyReportsPort.IN) {
        self.type = type
        self.portIN = portIN
    }

    func load() async {
        do {
            let results = try await portIN.fetchReports(of: type, filters: filters, searchText: searchText)
            await MainActor.run { self.reports = results }
        } catch {
            await MainActor.run { self.reports = [] }
        }
    }
}

