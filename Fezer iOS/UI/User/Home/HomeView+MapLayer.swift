import SwiftUI
import MapKit

extension HomeView {
    @ViewBuilder
    var mapLayer: some View {
        HomeMapView(
            region: $homeLocationManager.region,
            selectedPin: $selectedHomePin,
            pins: mapPins,
            namespace: pinToCardNamespace,
            onSelectPin: { pin in
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    selectedHomePin = pin
                    isAssignmentExpanded = false
                }
                // Smooth zoom to the selected pin
                let currentSpan = homeLocationManager.region.span
                let targetSpan = MKCoordinateSpan(latitudeDelta: max(currentSpan.latitudeDelta * 0.35, 0.01),
                                                  longitudeDelta: max(currentSpan.longitudeDelta * 0.35, 0.01))
                withAnimation(.easeInOut(duration: 0.35)) {
                    homeLocationManager.region = MKCoordinateRegion(
                        center: pin.coordinate,
                        span: targetSpan
                    )
                }
            },
            onLongPressLocation: { coord in
                let gen = UIImpactFeedbackGenerator(style: .medium)
                gen.impactOccurred()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    isAssignmentExpanded = false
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
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    isAssignmentExpanded = false
                }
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
                    } else if kind == "team" {
                        instantCreateTeam(at: coord, address: address)
                    } else if kind == "inventory" {
                        instantCreateInventoryPin(at: coord, address: address)
                    } else if kind == "custom" {
                        let pinId = UUID()
                    let pin = HomeMapPin(id: pinId, coordinate: coord, kind: .custom, project: nil, customIcon: nil, customColorHex: nil, isPersisted: false)
                        homePins.append(pin)
                        selectedHomePin = pin
                        editingCustomPinId = pinId
                    }
                }
            },
            onNavigateToAddress: { address in openMaps(to: address) },
            onViewProject: { project in
                projectToPush = project
                isNavigatingToProject = true
            },
            onOpenTasks: { _ in
                isNavigatingToTasksList = true
            },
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
                        customIcon: homePins[idx].customIcon,
                        customColorHex: homePins[idx].customColorHex,
                        isPersisted: homePins[idx].isPersisted
                    )
                }
                if selectedHomePin?.id == id {
                    selectedHomePin = HomeMapPin(
                        id: selectedHomePin!.id,
                        coordinate: newCoord,
                        kind: selectedHomePin!.kind,
                        project: selectedHomePin!.project,
                        customIcon: selectedHomePin!.customIcon,
                        customColorHex: selectedHomePin!.customColorHex,
                        isPersisted: selectedHomePin!.isPersisted
                    )
                }
                if let movedPin = homePins.first(where: { $0.id == id }), movedPin.isPersisted {
                    Task { try? await PinsService.shared.updatePin(id: id, latitude: newCoord.latitude, longitude: newCoord.longitude) }
                }
            },
            onLongPressPin: { pin in
                selectedHomePin = pin
                if pin.kind == .custom { editingCustomPinId = pin.id }
            }
        )
    }
}


