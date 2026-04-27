import SwiftUI
import MapKit
import CoreLocation

extension MapScreen {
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
        case .site: return pin.site?.name ?? "Place"
        case .task: return "Task"
        case .team: return "Team"
        case .inventory: return "Inventory"
        case .store: return "Store"
        case .draft: return "Selected Location"
        }
    }

    func subtitleFor(_ pin: HomeMapPin) -> String? {
        switch pin.kind {
        case .project:
            return pin.project?.displayLocation
        case .site:
            if let t = pin.site?.locationType, !t.isEmpty {
                return t.replacingOccurrences(of: "_", with: " ").capitalized
            }
            return nil
        case .task, .team, .inventory, .store:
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

}

