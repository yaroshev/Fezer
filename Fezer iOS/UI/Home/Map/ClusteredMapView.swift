import QuartzCore
import SwiftUI
import MapKit
import UniformTypeIdentifiers

// MARK: - Clustered Map (MKMapView-backed)
struct ClusteredMapView: UIViewRepresentable {
    @Binding var region: MKCoordinateRegion
    var mapKitBridge: HomeMapKitBridge
    var pins: [HomeMapPin]
    var selectedPin: HomeMapPin?
    let onSelectPin: (HomeMapPin) -> Void
    let onLongPressLocation: (CLLocationCoordinate2D) -> Void
    let onDropItem: (String, CLLocationCoordinate2D) -> Void
    var acceptDrops: Bool = true
    let onMovePin: (UUID, CLLocationCoordinate2D) -> Void
    let onLongPressPin: (HomeMapPin) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.pointOfInterestFilter = .includingAll
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.isRotateEnabled = true
        mapView.isPitchEnabled = true
        mapView.showsUserLocation = true
        mapView.userTrackingMode = .none
        mapView.setRegion(region, animated: false)
        mapKitBridge.mapView = mapView

        mapView.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: Coordinator.pinReuseId)
        mapView.register(ClusterAnnotationView.self, forAnnotationViewWithReuseIdentifier: Coordinator.clusterReuseId)

        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        mapView.addGestureRecognizer(longPress)

        let drop = UIDropInteraction(delegate: context.coordinator)
        mapView.addInteraction(drop)
        context.coordinator.mapView = mapView

        return mapView
    }

    static func dismantleUIView(_ uiView: MKMapView, coordinator: Coordinator) {
        if coordinator.parent.mapKitBridge.mapView === uiView {
            coordinator.parent.mapKitBridge.mapView = nil
        }
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        mapKitBridge.mapView = mapView
        // Never follow device / course heading; manual rotate stays until the user resets (compass control).
        if mapView.userTrackingMode != .none {
            mapView.setUserTrackingMode(.none, animated: false)
        }

        // Sync SwiftUI → map when the binding changed (programmatic recenter, pin focus). User-driven
        // pan/rotate updates the binding synchronously in `regionDidChangeAnimated` so we do not hit this
        // with a stale `region` while the user is rotating — that used to re-apply `setRegion` and fight the gesture.
        if !mapView.region.isApproximatelyEqual(to: region) && !context.coordinator.pendingUserRegionSync {
            context.coordinator.programmaticRegionChange = true
            applyRegion(fromSwiftUIBinding: region, to: mapView, animated: true)
        }

        let existingPins = mapView.annotations.compactMap { $0 as? PinAnnotation }
        var existingMap: [UUID: CLLocationCoordinate2D] = [:]
        existingPins.forEach { existingMap[$0.pin.id] = $0.coordinate }

        var needsUpdate = existingPins.count != pins.count
        if !needsUpdate {
            for pin in pins {
                guard let current = existingMap[pin.id] else { needsUpdate = true; break }
                if !current.isApproximatelyEqual(to: pin.coordinate) { needsUpdate = true; break }
            }
        }

        if needsUpdate {
            let toRemove = mapView.annotations.filter { !($0 is MKUserLocation) }
            mapView.removeAnnotations(toRemove)
            let annotations = pins.map { PinAnnotation(pin: $0) }
            mapView.addAnnotations(annotations)
        }

        context.coordinator.acceptDrops = acceptDrops

        var latestPinsById: [UUID: HomeMapPin] = [:]
        for pin in pins { latestPinsById[pin.id] = pin }
        for annotation in mapView.annotations {
            guard let pinAnno = annotation as? PinAnnotation else { continue }
            if let latest = latestPinsById[pinAnno.pin.id] {
                pinAnno.pin = latest
                if let view = mapView.view(for: annotation) as? MKMarkerAnnotationView {
                    let (glyph, tint) = Coordinator.symbolAndColor(for: latest)
                    if let image = UIImage(systemName: glyph) {
                        view.glyphImage = image
                        view.glyphText = nil
                    } else {
                        view.glyphImage = nil
                        view.glyphText = nil
                    }
                    view.markerTintColor = tint
                }
            }
        }
    }

    /// `MKMapView.setRegion` snaps to north-up. The `region` binding only carries center/span, so re-apply heading/pitch after syncing from SwiftUI (pin focus, etc.).
    /// Animated `setRegion` can reset heading on a later run loop turn; a follow-up restore keeps user rotation.
    private func applyRegion(fromSwiftUIBinding region: MKCoordinateRegion, to mapView: MKMapView, animated: Bool) {
        let heading = mapView.camera.heading
        let pitch = mapView.camera.pitch
        mapView.setRegion(region, animated: animated)
        func restoreHeadingPitch() {
            mapView.camera.heading = heading
            mapView.camera.pitch = pitch
        }
        restoreHeadingPitch()
        guard animated else { return }
        DispatchQueue.main.async {
            restoreHeadingPitch()
        }
    }

    // MARK: - Coordinator
    final class Coordinator: NSObject, MKMapViewDelegate, UIDropInteractionDelegate {
        static let pinReuseId = "Pin"
        static let clusterReuseId = "Cluster"

        var parent: ClusteredMapView
        weak var mapView: MKMapView?
        var acceptDrops: Bool = true
        var programmaticRegionChange: Bool = false
        var pendingUserRegionSync: Bool = false

        init(_ parent: ClusteredMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }

            if let cluster = annotation as? MKClusterAnnotation {
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: Self.clusterReuseId, for: cluster) as! ClusterAnnotationView
                view.configure(with: cluster)
                return view
            }

            guard let pinAnno = annotation as? PinAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: Self.pinReuseId, for: pinAnno) as! MKMarkerAnnotationView
            view.clusteringIdentifier = "fezer.pin"
            view.canShowCallout = false
            view.displayPriority = .defaultHigh
            view.isDraggable = true
            let (glyph, tint) = Coordinator.symbolAndColor(for: pinAnno.pin)
            if let image = UIImage(systemName: glyph) {
                view.glyphImage = image
            } else {
                view.glyphText = nil
            }
            view.markerTintColor = tint
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            defer { mapView.deselectAnnotation(view.annotation, animated: false) }

            if let cluster = view.annotation as? MKClusterAnnotation {
                let members = cluster.memberAnnotations
                let heading = mapView.camera.heading
                let pitch = mapView.camera.pitch
                func restoreHeadingPitch() {
                    mapView.camera.heading = heading
                    mapView.camera.pitch = pitch
                }
                CATransaction.begin()
                CATransaction.setCompletionBlock {
                    restoreHeadingPitch()
                    DispatchQueue.main.async {
                        restoreHeadingPitch()
                    }
                }
                mapView.showAnnotations(members, animated: true)
                CATransaction.commit()
                restoreHeadingPitch()
                return
            }
            if let pinAnno = view.annotation as? PinAnnotation {
                parent.onSelectPin(pinAnno.pin)
                return
            }
        }

        func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
            parent.mapKitBridge.updateRotationFromMap(mapView)
        }

        func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
            guard mode != .none else { return }
            mapView.setUserTrackingMode(.none, animated: false)
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            parent.mapKitBridge.updateRotationFromMap(mapView)
            if programmaticRegionChange {
                programmaticRegionChange = false
                return
            }
            let newRegion = mapView.region
            guard !newRegion.isApproximatelyEqual(to: parent.region) else { return }
            // Defer binding update to avoid "publishing changes from within view updates".
            // `pendingUserRegionSync` prevents `updateUIView` from re-applying a stale region
            // (which would snap north-up) while the async update is in flight.
            pendingUserRegionSync = true
            DispatchQueue.main.async {
                self.parent.region = newRegion
                self.pendingUserRegionSync = false
            }
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let mapView = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: mapView)
            if let hitView = mapView.hitTest(point, with: nil) as? MKAnnotationView,
               let pinAnno = hitView.annotation as? PinAnnotation {
                parent.onLongPressPin(pinAnno.pin)
                return
            }
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            parent.onLongPressLocation(coordinate)
        }

        func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
            guard acceptDrops else { return false }
            return session.hasItemsConforming(toTypeIdentifiers: [UTType.text.identifier])
        }

        func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
            let operation: UIDropOperation = (acceptDrops && session.hasItemsConforming(toTypeIdentifiers: [UTType.text.identifier])) ? .copy : .forbidden
            return UIDropProposal(operation: operation)
        }

        func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
            guard acceptDrops, let mapView = mapView else { return }
            let location = session.location(in: mapView)
            let coordinate = mapView.convert(location, toCoordinateFrom: mapView)
            session.loadObjects(ofClass: NSString.self) { items in
                if let kind = (items.first as? String) ?? (items.first as? NSString as String?) {
                    self.parent.onDropItem(kind, coordinate)
                }
            }
        }

        static func symbolAndColor(for pin: HomeMapPin) -> (String, UIColor) {
            switch pin.kind {
            case .project:
                return ("building.2.fill", UIColor.systemBlue)
            case .site:
                return ("mappin.circle.fill", UIColor.systemIndigo)
            case .task:
                return ("checkmark.seal.fill", UIColor.systemGreen)
            case .team:
                return ("person.3.fill", UIColor.systemPurple)
            case .inventory:
                return ("shippingbox", UIColor.systemOrange)
            case .store:
                return ("bag.fill", UIColor.systemTeal)
            case .draft:
                return ("mappin.and.ellipse", UIColor.systemRed)
            }
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, didChange newState: MKAnnotationView.DragState, fromOldState oldState: MKAnnotationView.DragState) {
            switch newState {
            case .ending, .canceling:
                if let pinAnno = view.annotation as? PinAnnotation {
                    parent.onMovePin(pinAnno.pin.id, pinAnno.coordinate)
                }
                view.setDragState(.none, animated: true)
            default:
                break
            }
        }
    }
}

// MARK: - Pin Annotation Wrapper
final class PinAnnotation: NSObject, MKAnnotation {
    var pin: HomeMapPin
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String? { nil }

    init(pin: HomeMapPin) {
        self.pin = pin
        self.coordinate = pin.coordinate
        super.init()
    }
}

// MARK: - Cluster Annotation View
final class ClusterAnnotationView: MKAnnotationView {
    private let countLabel = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        frame = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer.cornerRadius = 20
        backgroundColor = UIColor.systemBlue
        layer.borderColor = UIColor.white.cgColor
        layer.borderWidth = 2

        countLabel.textColor = .white
        countLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        countLabel.textAlignment = .center
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(countLabel)
        NSLayoutConstraint.activate([
            countLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            countLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            countLabel.topAnchor.constraint(equalTo: topAnchor),
            countLabel.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func configure(with cluster: MKClusterAnnotation) {
        let count = cluster.memberAnnotations.count
        countLabel.text = "\(count)"
    }
}

// MARK: - Utilities
private extension MKCoordinateRegion {
    func isApproximatelyEqual(to other: MKCoordinateRegion, epsilon: CLLocationDegrees = 0.0001) -> Bool {
        abs(center.latitude - other.center.latitude) < epsilon &&
        abs(center.longitude - other.center.longitude) < epsilon &&
        abs(span.latitudeDelta - other.span.latitudeDelta) < epsilon &&
        abs(span.longitudeDelta - other.span.longitudeDelta) < epsilon
    }
}

private extension CLLocationCoordinate2D {
    func isApproximatelyEqual(to other: CLLocationCoordinate2D, epsilon: CLLocationDegrees = 0.0001) -> Bool {
        abs(latitude - other.latitude) < epsilon && abs(longitude - other.longitude) < epsilon
    }
}
