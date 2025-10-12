import SwiftUI
import MapKit
import UniformTypeIdentifiers

// Simple SwiftUI overlay enabling drop detection mapped to map coordinates
struct MapDropOverlay: View {
    @Binding var region: MKCoordinateRegion
    let onDrop: (String, CLLocationCoordinate2D) -> Void

    var body: some View {
        GeometryReader { geo in
            Color.clear
                .contentShape(Rectangle())
                .onDrop(of: [UTType.text.identifier], isTargeted: nil) { providers, location in
                    guard let provider = providers.first else { return false }
                    provider.loadItem(forTypeIdentifier: UTType.text.identifier, options: nil) { item, _ in
                        if let data = item as? Data, let kind = String(data: data, encoding: .utf8) {
                            let coord = convert(point: CGPoint(x: location.x, y: location.y), in: geo.size, region: region)
                            onDrop(kind, coord)
                        } else if let str = item as? String {
                            let coord = convert(point: CGPoint(x: location.x, y: location.y), in: geo.size, region: region)
                            onDrop(str, coord)
                        }
                    }
                    return true
                }
        }
    }

    private func convert(point: CGPoint, in size: CGSize, region: MKCoordinateRegion) -> CLLocationCoordinate2D {
        // Approx conversion using linear interpolation around current region
        let latPerPoint = region.span.latitudeDelta / size.height
        let lonPerPoint = region.span.longitudeDelta / size.width
        let lat = region.center.latitude + (Double(point.y - size.height/2) * latPerPoint)
        let lon = region.center.longitude + (Double(point.x - size.width/2) * lonPerPoint)
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}


