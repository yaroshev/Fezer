import SwiftUI

struct LocationPinOverlay: View {
    let locations: [LocationWithProgress]
    let drawingId: UUID
    let drawingSize: CGSize
    var pendingPin: CGPoint?
    var onTapPin: ((LocationWithProgress) -> Void)? = nil

    private var pinnedLocations: [LocationWithProgress] {
        locations.filter { $0.drawingId == drawingId && $0.geometryX != nil && $0.geometryY != nil }
    }

    var body: some View {
        ZStack {
            ForEach(pinnedLocations) { loc in
                pinView(for: loc)
                    .position(
                        x: loc.geometryX! * drawingSize.width,
                        y: loc.geometryY! * drawingSize.height
                    )
                    .onTapGesture { onTapPin?(loc) }
            }

            if let point = pendingPin {
                pendingPinView
                    .position(
                        x: point.x * drawingSize.width,
                        y: point.y * drawingSize.height
                    )
            }
        }
        .allowsHitTesting(onTapPin != nil)
    }

    private func pinView(for loc: LocationWithProgress) -> some View {
        VStack(spacing: 2) {
            Image(systemName: loc.locationTypeEnum.icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(loc.locationTypeEnum.color))
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)

            Text(loc.name)
                .font(.system(size: 8, weight: .bold))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var pendingPinView: some View {
        Circle()
            .fill(Color.accentColor)
            .frame(width: 14, height: 14)
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .accentColor.opacity(0.5), radius: 4)
    }
}
