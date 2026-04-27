import SwiftUI

struct ProjectPinCardView: View {
    let project: Obj
    let onNavigate: (String) -> Void
    let onViewProject: (Obj) -> Void
    let peopleCount: Int
    let inventoryTotalFormatted: String
    let attentionCount: Int
    var onTapPeople: () -> Void = {}
    var onTapInventory: () -> Void = {}
    var onTapAttention: () -> Void = {}

    var body: some View {
        VStack(alignment: .center, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "building.2.fill")
                    .foregroundColor(.blue)
                Text(project.name)
                    .font(.system(size: 18, weight: .semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            if let location = project.meta.string("location"), !location.isEmpty {
                Text(location)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
            }

            HStack(spacing: 12) {
                if let address = project.meta.string("location"), !address.isEmpty {
                    Button(action: { onNavigate(address) }) {
                        Label("Navigate", systemImage: "map")
                    }
                    .buttonStyle(.bordered)
                }
                Button(action: { onViewProject(project) }) {
                    Label("View Project", systemImage: "arrow.right.circle.fill")
                }
                .buttonStyle(.borderedProminent)
            }

            Divider()
                .padding(.top, 2)

            HStack(spacing: 10) {
                statButton(title: "People", value: "\(peopleCount)", systemImage: "person.2.fill", action: onTapPeople)
                statButton(title: "Inventory", value: inventoryTotalFormatted, systemImage: "shippingbox.fill", action: onTapInventory)
                statButton(title: "Attention", value: "\(attentionCount)", systemImage: "exclamationmark.triangle.fill", action: onTapAttention)
            }
        }
        .padding(14)
        .frame(maxWidth: 360)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
    }

    private func statButton(title: String, value: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .foregroundColor(.blue)
                    Text(value)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.primary)
                }
                Text(title.uppercased())
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// Preview removed — requires live Obj instance


