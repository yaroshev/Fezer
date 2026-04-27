import Combine
import CoreLocation
import MapKit

/// Holds the active `MKMapView` for chrome like `MKCompassButton`. Rotation visibility is updated only from `MKMapViewDelegate` (not SwiftUI layout).
final class HomeMapKitBridge: ObservableObject {
    weak var mapView: MKMapView? {
        didSet {
            guard oldValue !== mapView else { return }
            // Defer to avoid publishing during SwiftUI view updates
            // (e.g. dismantleUIView setting mapView = nil).
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.mapView == nil { self.isMapRotatedFromNorth = false }
                self.objectWillChange.send()
            }
        }
    }

    /// True when the map camera heading is away from north-up (user rotated the map).
    private(set) var isMapRotatedFromNorth: Bool = false {
        didSet {
            guard oldValue != isMapRotatedFromNorth else { return }
            objectWillChange.send()
        }
    }

    func updateRotationFromMap(_ mapView: MKMapView) {
        let rotated = Self.isRotatedFromNorth(mapView.camera.heading)
        guard rotated != isMapRotatedFromNorth else { return }
        // Defer to avoid "publishing changes from within view updates" when called
        // from MKMapViewDelegate callbacks during a SwiftUI layout pass.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isMapRotatedFromNorth != rotated else { return }
            self.isMapRotatedFromNorth = rotated
        }
    }

    /// Small epsilon so floating-point “0°” doesn’t flicker; still clearly “rotated” when the user turns the map.
    private static func isRotatedFromNorth(_ heading: CLLocationDirection) -> Bool {
        var h = heading.truncatingRemainder(dividingBy: 360)
        if h < 0 { h += 360 }
        return h > 1.5 && h < 358.5
    }
}
