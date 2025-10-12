import Foundation

struct ReportFilters: Equatable {
    var projectId: UUID? = nil
    var authorId: UUID? = nil
    var clientId: UUID? = nil
    var startDate: Date? = nil
    var endDate: Date? = nil
}

