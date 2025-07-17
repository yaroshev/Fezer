import SwiftUI
import PhotosUI

/// Lightweight wrapper around `PhotosPicker` that binds a selected `UIImage`.
struct PhotoPickerView: View {
    @State private var selectedItem: PhotosPickerItem? = nil
    @Binding var image: UIImage?
    var placeholder: String

    init(image: Binding<UIImage?>, placeholder: String) {
        self._image = image
        self.placeholder = placeholder
    }

    var body: some View {
        VStack {
            if let uiImage = image {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 80, height: 80)
                    .clipped()
                    .cornerRadius(8)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.1))
                        .frame(width: 80, height: 80)
                    Text(placeholder.prefix(1))
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
            }
        }
        .overlay(
            PhotosPicker(selection: $selectedItem, matching: .images) {
                EmptyView()
            }
            .onChange(of: selectedItem) { _ in
                Task {
                    if let data = try? await selectedItem?.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: data) {
                        await MainActor.run { image = uiImg }
                    }
                }
            }
        )
    }
}

#if DEBUG
#Preview {
    PhotoPickerView(image: .constant(nil), placeholder: "Before")
}
#endif 