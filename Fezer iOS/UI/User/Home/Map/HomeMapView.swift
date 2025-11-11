import SwiftUI
import MapKit

struct HomeMapView: View {
    @Binding var region: MKCoordinateRegion
    @Binding var selectedPin: HomeMapPin?
    let pins: [HomeMapPin]
    var namespace: Namespace.ID? = nil
    let onSelectPin: (HomeMapPin) -> Void
    let onLongPressLocation: (CLLocationCoordinate2D) -> Void
    let onDropItem: (String, CLLocationCoordinate2D) -> Void
    let onNavigateToAddress: (String) -> Void
    let onViewProject: (Project) -> Void
    let onOpenTasks: (UUID?) -> Void
    let onOpenReports: (UUID?) -> Void
    let onMovePin: (UUID, CLLocationCoordinate2D) -> Void
    let onLongPressPin: (HomeMapPin) -> Void

    init(
        region: Binding<MKCoordinateRegion>,
        selectedPin: Binding<HomeMapPin?>,
        pins: [HomeMapPin] = [],
        namespace: Namespace.ID? = nil,
        onSelectPin: @escaping (HomeMapPin) -> Void = { _ in },
        onLongPressLocation: @escaping (CLLocationCoordinate2D) -> Void = { _ in },
        onDropItem: @escaping (String, CLLocationCoordinate2D) -> Void = { _, _ in },
        onNavigateToAddress: @escaping (String) -> Void = { _ in },
        onViewProject: @escaping (Project) -> Void = { _ in },
        onOpenTasks: @escaping (UUID?) -> Void = { _ in },
        onOpenReports: @escaping (UUID?) -> Void = { _ in },
        onMovePin: @escaping (UUID, CLLocationCoordinate2D) -> Void = { _, _ in },
        onLongPressPin: @escaping (HomeMapPin) -> Void = { _ in }
    ) {
        self._region = region
        self._selectedPin = selectedPin
        self.pins = pins
        self.namespace = namespace
        self.onSelectPin = onSelectPin
        self.onLongPressLocation = onLongPressLocation
        self.onDropItem = onDropItem
        self.onNavigateToAddress = onNavigateToAddress
        self.onViewProject = onViewProject
        self.onOpenTasks = onOpenTasks
        self.onOpenReports = onOpenReports
        self.onMovePin = onMovePin
        self.onLongPressPin = onLongPressPin
    }

    // Map view no longer embeds the drop overlay directly; parent owns it to control tap hierarchy
    var body: some View {
        ClusteredMapView(
            region: $region,
            pins: pins,
            selectedPin: selectedPin,
            onSelectPin: onSelectPin,
            onLongPressLocation: onLongPressLocation,
            onDropItem: onDropItem,
            acceptDrops: true,
            onMovePin: onMovePin,
            onLongPressPin: onLongPressPin
        )
    }
}


