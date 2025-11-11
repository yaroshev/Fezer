import SwiftUI

struct QuickPreviewOverlayView: View {
    let pin: HomeMapPin
    let title: String
    let subtitle: String?
    let address: String?
    let onClose: () -> Void
    let onNavigate: () -> Void
    let onViewProject: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: symbolFor(pin))
                            .foregroundColor(.blue)
                        Text(title)
                            .font(.system(size: 16, weight: .semibold))
                            .lineLimit(1)
                    }
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    HStack(spacing: 10) {
                        Button(action: onClose) {
                            Label("Close", systemImage: "xmark.circle.fill")
                        }
                        .buttonStyle(.bordered)
                        if let addr = address, !addr.isEmpty {
                            Button(action: onNavigate) {
                                Label("Navigate", systemImage: "map")
                            }
                            .buttonStyle(.bordered)
                        }
                        if pin.kind == .project {
                            Button(action: onViewProject) {
                                Label("View Project", systemImage: "arrow.right.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
                .padding(12)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                .padding(.trailing, 16)
                .padding(.bottom, 24)
            }
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: true)
        .allowsHitTesting(true)
    }

    private func symbolFor(_ pin: HomeMapPin) -> String {
        switch pin.kind {
        case .project: return "building.2.fill"
        case .task: return "checkmark.seal.fill"
        case .team: return "person.3.fill"
        case .inventory: return "shippingbox"
        case .store: return "bag.fill"
        case .draft: return "mappin.and.ellipse"
        case .custom: return pin.customIcon ?? "mappin"
        }
    }
}


