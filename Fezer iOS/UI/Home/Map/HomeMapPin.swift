import Foundation
import CoreLocation

struct HomeMapPin: Identifiable, Equatable {
    enum Kind: Hashable {
        case project
        case site
        case task
        case team
        case inventory
        case store
        case draft
    }
    let id: UUID
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    var project: Obj?
    /// V2 `site` object (office, warehouse, yard, …) when `kind == .site`.
    var site: Obj? = nil
}

// MARK: - Equatable
extension HomeMapPin {
    static func == (lhs: HomeMapPin, rhs: HomeMapPin) -> Bool {
        return lhs.id == rhs.id
    }
}

