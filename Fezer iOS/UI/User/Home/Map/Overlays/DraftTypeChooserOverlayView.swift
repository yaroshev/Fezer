import SwiftUI
import MapKit

struct DraftTypeChooserOverlayView: View {
    let coordinate: CLLocationCoordinate2D
    let region: MKCoordinateRegion
    let onSelectProject: () -> Void
    let onSelectTask: () -> Void
    let onSelectTeam: () -> Void
    let onSelectInventory: () -> Void
    let onSelectCustom: () -> Void
    let onClose: () -> Void

    @State private var contentSize: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let pt = projectedPoint(for: coordinate, in: proxy.size)
            ZStack {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { onClose() }
                HStack(spacing: 8) {
                    chooserPill(icon: "building.2.fill", title: "Project", action: onSelectProject)
                    chooserPill(icon: "checkmark.seal.fill", title: "Task", action: onSelectTask)
                    chooserPill(icon: "person.3.fill", title: "Team", action: onSelectTeam)
                    chooserPill(icon: "shippingbox", title: "Inventory", action: onSelectInventory)
                    chooserPill(icon: "star", title: "Custom", action: onSelectCustom)
                }
                .padding(8)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                .background(SizeReader { newSize in contentSize = newSize })
                .position(
                    x: {
                        let inset: CGFloat = 12
                        let halfW = max(1, contentSize.width / 2)
                        return min(max(pt.x, inset + halfW), proxy.size.width - inset - halfW)
                    }(),
                    y: {
                        let inset: CGFloat = 12
                        let halfH = max(1, contentSize.height / 2)
                        let belowCenter = pt.y + 44 + halfH
                        let fitsBelow = (belowCenter + inset) <= proxy.size.height
                        if fitsBelow {
                            return min(belowCenter, proxy.size.height - inset - halfH)
                        } else {
                            let aboveCenter = pt.y - 44 - halfH
                            return max(aboveCenter, inset + halfH)
                        }
                    }()
                )
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { onClose() }
            }
        }
        .transition(.opacity)
    }

    private func chooserPill(icon: String, title: String, action: @escaping () -> Void) -> some View {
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

    private func projectedPoint(for coordinate: CLLocationCoordinate2D, in size: CGSize) -> CGPoint {
        let lonMin = region.center.longitude - region.span.longitudeDelta / 2
        let lonMax = region.center.longitude + region.span.longitudeDelta / 2
        let latMin = region.center.latitude - region.span.latitudeDelta / 2
        let latMax = region.center.latitude + region.span.latitudeDelta / 2
        let xRatio = CGFloat((coordinate.longitude - lonMin) / (lonMax - lonMin))
        let yRatio = CGFloat((coordinate.latitude - latMin) / (latMax - latMin))
        let x = max(0, min(size.width, xRatio * size.width))
        let y = max(0, min(size.height, (1 - yRatio) * size.height))
        return CGPoint(x: x, y: y)
    }
}

private struct SizeReader: View {
    let onChange: (CGSize) -> Void
    var body: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear { onChange(geo.size) }
                .onChange(of: geo.size) { newSize in onChange(newSize) }
        }
    }
}


