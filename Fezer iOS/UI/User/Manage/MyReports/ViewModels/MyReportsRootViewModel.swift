import Foundation

@MainActor
final class MyReportsRootViewModel: ObservableObject {
    let availableTypes: [ReportType] = ReportType.allCases
}

