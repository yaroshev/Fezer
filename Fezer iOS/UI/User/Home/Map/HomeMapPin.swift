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
        case custom
    }
    let id: UUID
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    var project: Project?
    // Customization (for .custom kind)
    var customIcon: String? = nil
    var customColorHex: String? = nil
    // Persistence state for custom pins
    var isPersisted: Bool = false
}

// MARK: - Equatable
extension HomeMapPin {
    static func == (lhs: HomeMapPin, rhs: HomeMapPin) -> Bool {
        return lhs.id == rhs.id
    }
}


