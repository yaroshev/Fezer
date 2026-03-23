import SwiftUI

struct InventoryLoadMoreSection: View {
    let label: String
    let isLoading: Bool
    let onLoadMore: () -> Void

    var body: some View {
        Section {
            Button(action: onLoadMore) {
                HStack {
                    Spacer()
                    if isLoading {
                        ProgressView()
                            .padding(.vertical, 8)
                    } else {
                        Text(label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 12)
            }
            .disabled(isLoading)
        }
    }
}

struct InventoryLinearLoadingState: View {
    var tint: Color = .accentColor

    var body: some View {
        VStack(spacing: 0) {
            ProgressView()
                .progressViewStyle(.linear)
                .tint(tint)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
