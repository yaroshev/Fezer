import Foundation

@MainActor
class AdminAvailabilityViewModel: ObservableObject {
    @Published private(set) var usersAvailability: [UUID: [Availability]] = [:]
    @Published private(set) var users: [User] = []
    @Published var loading = false
    @Published var errorMessage: String?
    
    private let userService = UserManagementService.shared
    private let availabilityService = AvailabilityService.shared
    private static let calendar = Calendar.current
    
    func load() async {
        loading = true
        defer { loading = false }
        do {
            users = try await userService.fetchAllUsers().filter { $0.role == .employee }
            let start = Self.calendar.startOfDay(for: Date())
            guard let end = Self.calendar.date(byAdding: .day, value: 13, to: start) else { return }
            let allAvail = try await availabilityService.fetchAllAvailability(startDate: start, endDate: end)
            usersAvailability = Dictionary(grouping: allAvail, by: { $0.userId })
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    // Summary for a user
    func summaryText(for user: User) -> String {
        let avail = usersAvailability[user.id] ?? []
        let filled = avail.filter { $0.isAvailable }.count
        return "\(filled)/14"
    }
} 