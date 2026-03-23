import SwiftUI

/// Shared “random discovery” sheet used from Search and Home (particle globe).
struct DiscoveryRandomSheet: View {
    let item: SearchService.DiscoveryItem
    let onSearchForThis: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 8)

            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(categoryColor(item.entityType).opacity(0.12))
                .frame(width: 64, height: 64)
                .overlay {
                    Image(systemName: item.icon)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(categoryColor(item.entityType))
                }

            Text("Random Discovery")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(item.title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)

            Text(item.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Spacer()

            Button {
                onSearchForThis()
            } label: {
                Label("Search for this", systemImage: "magnifyingglass")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(.white)
            }
        }
        .padding(24)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func categoryColor(_ entityType: String) -> Color {
        SearchCategory(rawValue: entityType)?.color ?? .accentColor
    }
}
