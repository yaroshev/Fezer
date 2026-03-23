import Foundation
import SwiftUI

@MainActor
final class ProjectLocationsOverviewViewModel: ObservableObject {
    let projectId: UUID

    @Published var locationCount: Int = 0
    @Published var isLoading = false

    private let service = LocationService.shared

    init(projectId: UUID) {
        self.projectId = projectId
    }

    func load() async {
        isLoading = true
        do {
            let locations = try await service.fetchLocations(projectId: projectId)
            locationCount = locations.count
        } catch {
            locationCount = 0
        }
        isLoading = false
    }
}
