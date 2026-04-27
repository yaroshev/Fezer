import Foundation

enum ConnectionRequestError: LocalizedError {
    case noOrgMembership

    var errorDescription: String? {
        switch self {
        case .noOrgMembership:
            return "Join a company to send connection requests."
        }
    }
}
