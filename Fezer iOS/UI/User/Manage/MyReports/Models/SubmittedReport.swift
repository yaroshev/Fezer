import Foundation

// MARK: - Submitted Report Models

enum SubmittedReportStatus: String, Codable, CaseIterable {
    case draft
    case submitted
    case delivered
}

struct SubmittedReport: Identifiable, Hashable, Codable {
    let id: UUID
    let type: ReportType
    let title: String
    let projectId: UUID
    let projectName: String?
    let authorId: UUID?
    let authorName: String?
    let clientId: UUID?
    let clientName: String?
    let createdAt: Date
    let status: SubmittedReportStatus
}

