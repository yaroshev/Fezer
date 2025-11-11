import SwiftUI
import MapKit

struct CustomPinEditorOverlayView: View {
    let pin: HomeMapPin
    let region: MKCoordinateRegion
    let iconOptions: [String]
    let colorOptions: [(hex: String, color: Color)]
    let onApplyIcon: (String) -> Void
    let onApplyColor: (String) -> Void
    let onClose: () -> Void
    let onSave: () -> Void

    @State private var contentSize: CGSize = .zero
    @State private var hasInteracted: Bool = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let pt = projectedPoint(for: pin.coordinate, in: size)
            ZStack {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { onClose() }
                HStack(spacing: 12) {
                    // Live preview
                    ZStack {
                        Circle().fill(Color(pin.customColorHex ?? "#64748B")).frame(width: 34, height: 34)
                        Image(systemName: pin.customIcon ?? "mappin")
                            .foregroundColor(.white)
                    }
                    .padding(.trailing, 4)

                    VStack(alignment: .leading, spacing: 8) {
                        // Icons row
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(iconOptions, id: \.self) { icon in
                                    Button(action: { hasInteracted = true; onApplyIcon(icon) }) {
                                        Image(systemName: icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.primary)
                                            .frame(width: 28, height: 28)
                                            .background(Color(.systemGray6))
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        // Colors row
                        HStack(spacing: 8) {
                            ForEach(colorOptions, id: \.hex) { opt in
                                Button(action: { hasInteracted = true; onApplyColor(opt.hex) }) {
                                    Circle()
                                        .fill(opt.color)
                                        .frame(width: 18, height: 18)
                                        .overlay(Circle().stroke(Color.black.opacity(0.08), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Save button
                    Button(action: { onSave() }) {
                        Text("Save")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background((pin.customIcon != nil && pin.customColorHex != nil) ? Color.accentColor : Color.gray.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!(pin.customIcon != nil && pin.customColorHex != nil))

                    Button(action: { onClose() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color(.systemGray6))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                .background(SizeReader { newSize in contentSize = newSize })
                .position(
                    x: {
                        let inset: CGFloat = 12
                        let halfW = max(1, contentSize.width / 2)
                        return min(max(pt.x, inset + halfW), size.width - inset - halfW)
                    }(),
                    y: {
                        let inset: CGFloat = 12
                        let halfH = max(1, contentSize.height / 2)
                        let belowCenter = pt.y + 44 + halfH
                        let fitsBelow = (belowCenter + inset) <= size.height
                        if fitsBelow {
                            return min(belowCenter, size.height - inset - halfH)
                        } else {
                            let aboveCenter = pt.y - 44 - halfH
                            return max(aboveCenter, inset + halfH)
                        }
                    }()
                )
            }
            .onAppear {
                hasInteracted = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                    if !hasInteracted { onClose() }
                }
            }
        }
        .transition(.opacity)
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


