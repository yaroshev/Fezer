import SwiftUI

/// Company avatar: loads image from company.imageUrl or shows building icon placeholder.
struct CompanyAvatarView: View {
    let company: Company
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
        .task(id: company.imageUrl) {
            guard let urlString = company.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !urlString.isEmpty else {
                image = nil
                return
            }
            isLoading = true
            defer { isLoading = false }
            image = await CompanySupabaseService.shared.loadCompanyImage(from: urlString)
        }
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(Color.blue.gradient)
            Image(systemName: "building.2")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}
