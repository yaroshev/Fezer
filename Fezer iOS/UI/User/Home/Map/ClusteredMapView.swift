import SwiftUI
import MapKit
import UniformTypeIdentifiers

// MARK: - Clustered Map (MKMapView-backed)
struct ClusteredMapView: UIViewRepresentable {
    @Binding var region: MKCoordinateRegion
    var pins: [HomeMapPin]
    var selectedPin: HomeMapPin?
    let onSelectPin: (HomeMapPin) -> Void
    let onLongPressLocation: (CLLocationCoordinate2D) -> Void
    let onDropItem: (String, CLLocationCoordinate2D) -> Void
    var acceptDrops: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.pointOfInterestFilter = .includingAll
        mapView.showsCompass = true
        mapView.showsScale = false
        mapView.isRotateEnabled = true
        mapView.showsUserLocation = true
        // Do not auto-follow user; let UI control recentering explicitly
        mapView.userTrackingMode = .none
        mapView.setRegion(region, animated: false)

        // Register views for pins and clusters
        mapView.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: Coordinator.pinReuseId)
        mapView.register(ClusterAnnotationView.self, forAnnotationViewWithReuseIdentifier: Coordinator.clusterReuseId)

        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        mapView.addGestureRecognizer(longPress)

        // Enable precise drop handling directly on MKMapView
        let drop = UIDropInteraction(delegate: context.coordinator)
        mapView.addInteraction(drop)
        context.coordinator.mapView = mapView

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        // Update region if changed significantly
        if !mapView.region.isApproximatelyEqual(to: region) {
            mapView.setRegion(region, animated: false)
        }

        // Sync annotations (simple strategy: replace all non-user annotations)
        let existing = mapView.annotations.filter { !($0 is MKUserLocation) }
        mapView.removeAnnotations(existing)
        let annotations = pins.map { PinAnnotation(pin: $0) }
        mapView.addAnnotations(annotations)

        // Keep drop toggle in sync
        context.coordinator.acceptDrops = acceptDrops
    }

    // MARK: - Coordinator
    final class Coordinator: NSObject, MKMapViewDelegate, UIDropInteractionDelegate {
        static let pinReuseId = "Pin"
        static let clusterReuseId = "Cluster"

        let parent: ClusteredMapView
        weak var mapView: MKMapView?
        var acceptDrops: Bool = true

        init(_ parent: ClusteredMapView) {
            self.parent = parent
        }

        // Pin + Cluster views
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
            // Style per pin kind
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
                // Zoom into cluster
                let members = cluster.memberAnnotations
                mapView.showAnnotations(members, animated: true)
                return
            }
            if let pinAnno = view.annotation as? PinAnnotation {
                parent.onSelectPin(pinAnno.pin)
                return
            }
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let mapView = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            parent.onLongPressLocation(coordinate)
        }

        // MARK: - UIDropInteractionDelegate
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

        // Helpers
        private static func symbolAndColor(for pin: HomeMapPin) -> (String, UIColor) {
            switch pin.kind {
            case .project:
                return ("building.2.fill", UIColor.systemBlue)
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
    }
}

// MARK: - Pin Annotation Wrapper
final class PinAnnotation: NSObject, MKAnnotation {
    let pin: HomeMapPin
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


