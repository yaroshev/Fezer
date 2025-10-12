import Foundation

@MainActor
protocol MyReportsPortIN {
    func fetchReports(of type: ReportType, filters: ReportFilters, searchText: String) async throws -> [SubmittedReport]
}

@MainActor
protocol MyReportsPortOUT {
    // Reserved for future mutations (delete, resend, etc.)
}

enum MyReportsPort {
    static var IN: MyReportsPortIN = StubMyReportsPortIN.shared
    static var OUT: MyReportsPortOUT? = nil
}

@MainActor
final class StubMyReportsPortIN: MyReportsPortIN {
    static let shared = StubMyReportsPortIN()
    private init() {}

    func fetchReports(of type: ReportType, filters: ReportFilters, searchText: String) async throws -> [SubmittedReport] {
        // Empty by design until DB integration
        return []
    }
}

