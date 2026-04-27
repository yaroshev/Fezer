import SwiftUI

struct SupplyAvatarView: View {
    let supply: Supply
    var size: CGFloat = 44

    @State private var image: UIImage?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isLoading {
                placeholder
                    .overlay(ProgressView().controlSize(.small))
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
        .task(id: supply.imageUrl) {
            guard let urlString = supply.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !urlString.isEmpty else {
                image = nil
                return
            }
            isLoading = true
            defer { isLoading = false }
            image = await SupplyService.shared.loadSupplyImage(from: urlString)
        }
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(supply.itemStatus.color.gradient)
            Image(systemName: supply.iconSystemName)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}
