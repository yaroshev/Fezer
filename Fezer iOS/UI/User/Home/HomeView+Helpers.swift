import SwiftUI
import MapKit
import CoreLocation

extension HomeView {
    func searchAndZoom() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        geocoder.geocodeAddressString(query) { placemarks, error in
            guard error == nil, let location = placemarks?.first?.location else { return }
            DispatchQueue.main.async {
                homeLocationManager.region = MKCoordinateRegion(
                    center: location.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                )
            }
        }
    }

    func openMaps(to address: String) {
        let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?daddr=\(encoded)") {
            openURL(url)
        }
    }

    var mapPins: [HomeMapPin] {
        var pins = homePins
        if let coord = draftCoordinate {
            pins.append(HomeMapPin(id: UUID(), coordinate: coord, kind: .draft))
        }
        return pins
    }

    func titleFor(_ pin: HomeMapPin) -> String {
        switch pin.kind {
        case .project: return pin.project?.name ?? "Project"
        case .task: return "Task"
        case .team: return "Team"
        case .inventory: return "Inventory"
        case .store: return "Store"
        case .draft: return "Selected Location"
        case .custom: return "Custom Pin"
        }
    }

    func subtitleFor(_ pin: HomeMapPin) -> String? {
        switch pin.kind {
        case .project:
            return pin.project?.displayLocation
        case .task, .team, .inventory, .store, .custom:
            return nil
        case .draft:
            return pendingInitialLocationText
        }
    }

    func chooserPill(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(.primary)
            .frame(width: 68)
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    var customIconOptions: [String] {
        ["mappin", "star.fill", "flag.fill", "hammer.fill", "wrench.and.screwdriver", "bolt.fill", "exclamationmark.triangle.fill", "camera.fill", "car.fill", "leaf.fill"]
    }
    var customColorOptions: [(hex: String, color: Color)] {
        [
            ("#4F46E5", Color(hex: "#4F46E5")),
            ("#0EA5E9", Color(hex: "#0EA5E9")),
            ("#10B981", Color(hex: "#10B981")),
            ("#F59E0B", Color(hex: "#F59E0B")),
            ("#EF4444", Color(hex: "#EF4444")),
            ("#EC4899", Color(hex: "#EC4899")),
            ("#64748B", Color(hex: "#64748B"))
        ]
    }

    func applyCustomIcon(_ icon: String) {
        guard let id = editingCustomPinId else { return }
        customEditorHasInteracted = true
        if let idx = homePins.firstIndex(where: { $0.id == id }) {
            homePins[idx].customIcon = icon
            if selectedHomePin?.id == id {
                selectedHomePin?.customIcon = icon
            }
        }
        if let idx = homePins.firstIndex(where: { $0.id == id }), homePins[idx].isPersisted {
            Task {
                do { try await PinsService.shared.updatePin(id: id, icon: icon) } catch { print("Failed to update pin icon: \(error)") }
            }
        }
    }

    func applyCustomColor(_ hex: String) {
        guard let id = editingCustomPinId else { return }
        customEditorHasInteracted = true
        if let idx = homePins.firstIndex(where: { $0.id == id }) {
            homePins[idx].customColorHex = hex
            if selectedHomePin?.id == id {
                selectedHomePin?.customColorHex = hex
            }
        }
        if let idx = homePins.firstIndex(where: { $0.id == id }), homePins[idx].isPersisted {
            Task {
                do { try await PinsService.shared.updatePin(id: id, color: hex) } catch { print("Failed to update pin color: \(error)") }
            }
        }
    }

    // Save the custom pin to the database; if incomplete, remove it
    func saveCustomPin() {
        guard let id = editingCustomPinId, let idx = homePins.firstIndex(where: { $0.id == id }) else { return }
        let pin = homePins[idx]
        let isComplete = (pin.customIcon != nil && pin.customColorHex != nil)
        guard isComplete else {
            // Incomplete setup: remove draft to avoid lingering
            homePins.removeAll { $0.id == id }
            if selectedHomePin?.id == id { selectedHomePin = nil }
            editingCustomPinId = nil
            return
        }
        // Persist pin
        Task {
            do {
                try await PinsService.shared.insertPin(
                    id: id,
                    pinType: "custom",
                    icon: pin.customIcon,
                    color: pin.customColorHex,
                    location: pendingInitialLocationText,
                    latitude: pin.coordinate.latitude,
                    longitude: pin.coordinate.longitude,
                    createdBy: user.id
                )
                // Mark as persisted and close editor
                if let j = homePins.firstIndex(where: { $0.id == id }) {
                    homePins[j].isPersisted = true
                }
                if selectedHomePin?.id == id {
                    selectedHomePin?.isPersisted = true
                }
            } catch {
                print("Failed to save custom pin: \(error)")
            }
            editingCustomPinId = nil
        }
    }

    // Cancel custom pin editing; if pin not persisted or incomplete, remove it
    func cancelCustomPinEditing() {
        guard let id = editingCustomPinId, let idx = homePins.firstIndex(where: { $0.id == id }) else {
            editingCustomPinId = nil
            return
        }
        let pin = homePins[idx]
        let isComplete = (pin.customIcon != nil && pin.customColorHex != nil)
        if !pin.isPersisted || !isComplete {
            homePins.remove(at: idx)
            if selectedHomePin?.id == id { selectedHomePin = nil }
        }
        editingCustomPinId = nil
    }
}


