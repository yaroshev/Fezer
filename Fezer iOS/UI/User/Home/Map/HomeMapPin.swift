import Foundation
import CoreLocation

struct HomeMapPin: Identifiable, Equatable {
    enum Kind: Hashable {
        case project
        case task
        case team
        case inventory
        case store
        case draft
    }
    let id: UUID
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    var project: Project?
}

// MARK: - Equatable
extension HomeMapPin {
    static func == (lhs: HomeMapPin, rhs: HomeMapPin) -> Bool {
        return lhs.id == rhs.id
    }
}


