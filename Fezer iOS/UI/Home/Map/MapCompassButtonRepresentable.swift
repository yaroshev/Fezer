import MapKit
import SwiftUI

/// UIKit `MKCompassButton` — MapKit handles **tap → reset map rotation to north** when `mapView` is set.
struct MapCompassButtonRepresentable: UIViewRepresentable {
    /// Matches the map/list circle in `OrbContainerView` (`circleDiameter`).
    static let sideLength: CGFloat = 40

    var mapView: MKMapView?

    func makeUIView(context: Context) -> MKCompassButton {
        let button = MKCompassButton(mapView: mapView ?? MKMapView(frame: .zero))
        button.compassVisibility = .visible
        return button
    }

    func updateUIView(_ button: MKCompassButton, context: Context) {
        button.mapView = mapView
        button.compassVisibility = mapView != nil ? .visible : .hidden
    }
}
