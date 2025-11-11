import SwiftUI

struct MapPinsToolbarView: View {
    @Binding var isVisible: Bool

    private struct Item: Identifiable { let id = UUID(); let image: String; let text: String; let color: Color; let dragId: String }
    private var items: [Item] {
        [
            Item(image: "building.2.fill", text: "Project", color: .blue, dragId: "project"),
            Item(image: "checkmark.seal.fill", text: "Task", color: .green, dragId: "task"),
            Item(image: "person.3.fill", text: "Team", color: .purple, dragId: "team"),
            Item(image: "shippingbox", text: "Inventory", color: .orange, dragId: "inventory"),
            Item(image: "bag.fill", text: "Store", color: .teal, dragId: "store"),
            Item(image: "star", text: "Custom", color: .pink, dragId: "custom")
        ]
    }

    var body: some View {
        Group {
            if isVisible {
                HStack(alignment: .top, spacing: 10) {
                    // Icons inside container
                    VStack(spacing: 12) {
                        ForEach(items) { it in
                            ToolbarCircleIcon(systemImage: it.image, color: it.color)
                                .onDrag { NSItemProvider(object: NSString(string: it.dragId)) }
                        }
                    }
                    .padding(8)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.black.opacity(0.08), lineWidth: 0.5)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 6)

                    // Pills outside container, aligned next to each icon row
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(items) { it in
                            ToolbarPill(text: it.text)
                        }
                    }
                    // Align pill centers with icon centers (match container padding and spacing)
                    .padding(.top, 8)
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: isVisible)
    }
}

private struct ToolbarCircleIcon: View {
    let systemImage: String
    let color: Color

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 28, height: 28)
            .background(color)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
    }
}

private struct ToolbarPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.primary)
            .frame(height: 28)
            .padding(.horizontal, 10)
            .background(.thinMaterial)
            .overlay(
                Capsule().stroke(Color.black.opacity(0.08), lineWidth: 0.5)
            )
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 3)
    }
}


