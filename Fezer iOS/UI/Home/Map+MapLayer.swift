import SwiftUI
import MapKit

extension MapScreen {
    func selectHomeMapPin(_ pin: HomeMapPin) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            selectedHomePin = pin
        }
        let currentSpan = homeLocationManager.region.span
        let targetSpan = MKCoordinateSpan(
            latitudeDelta: max(currentSpan.latitudeDelta * 0.35, 0.01),
            longitudeDelta: max(currentSpan.longitudeDelta * 0.35, 0.01)
        )
        withAnimation(.easeInOut(duration: 0.35)) {
            homeLocationManager.region = MKCoordinateRegion(center: pin.coordinate, span: targetSpan)
        }
    }

    @ViewBuilder
    var mapLayer: some View {
        HomeMapView(
            region: $homeLocationManager.region,
            selectedPin: $selectedHomePin,
            mapKitBridge: homeMapKitBridge,
            pins: mapPins,
            namespace: pinToCardNamespace,
            onSelectPin: { pin in
                selectHomeMapPin(pin)
            },
            onLongPressLocation: { coord in
                let gen = UIImpactFeedbackGenerator(style: .medium)
                gen.impactOccurred()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    draftCoordinate = coord
                }
                // If user dropped a specific pin kind recently, infer from pendingInitialLocationText marker
                let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
                    if let pm = placemarks?.first {
                        let parts = [pm.name, pm.locality, pm.administrativeArea, pm.country].compactMap { $0 }
                        pendingInitialLocationText = parts.joined(separator: ", ")
                    } else {
                        pendingInitialLocationText = String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
                    }
                }
                // Draft chooser appears near the pin until user selects
            },
            onDropItem: { kind, coord in
                let gen = UIImpactFeedbackGenerator(style: .medium)
                gen.impactOccurred()
                let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
                    let address: String? = {
                        if let pm = placemarks?.first {
                            let parts = [pm.name, pm.locality, pm.administrativeArea, pm.country].compactMap { $0 }
                            return parts.joined(separator: ", ")
                        } else {
                            return String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
                        }
                    }()
                    // Instant creation based on dropped kind
                    if kind == "project" {
                        instantCreateProject(at: coord, address: address)
                    } else if kind == "task" {
                        instantCreateTask(at: coord, address: address)
                    } else if kind == "site" {
                        instantCreateSite(at: coord, address: address)
                    } else if kind == "inventory" {
                        instantCreateInventoryPin(at: coord, address: address)
                    }
                }
            },
            onNavigateToAddress: { address in openMaps(to: address) },
            onViewProject: { project in
                selectedHomePin = nil
                projectToPush = project
            },
            onOpenTasks: { _ in isNavigatingToTasksList = true },
            onOpenReports: { _ in
                activeCreationSheet = .report
            },
            onMovePin: { id, newCoord in
                if let idx = homePins.firstIndex(where: { $0.id == id }) {
                    homePins[idx] = HomeMapPin(
                        id: homePins[idx].id,
                        coordinate: newCoord,
                        kind: homePins[idx].kind,
                        project: homePins[idx].project,
                        site: homePins[idx].site
                    )
                }
                if selectedHomePin?.id == id {
                    selectedHomePin = HomeMapPin(
                        id: selectedHomePin!.id,
                        coordinate: newCoord,
                        kind: selectedHomePin!.kind,
                        project: selectedHomePin!.project,
                        site: selectedHomePin!.site
                    )
                }
            },
            onLongPressPin: { pin in
                selectedHomePin = pin
            }
        )
    }
}

