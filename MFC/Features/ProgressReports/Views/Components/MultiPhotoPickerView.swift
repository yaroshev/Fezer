import SwiftUI
import PhotosUI
import UIKit

/// Picker that allows selecting multiple photos and binds them to an array of UIImage.
struct MultiPhotoPickerView: View {
    @State private var selectedItems: [PhotosPickerItem] = []
    @Binding var images: [UIImage]
    var placeholder: String

    init(images: Binding<[UIImage]>, placeholder: String) {
        self._images = images
        self.placeholder = placeholder
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if images.isEmpty {
                HStack {
                    Image(systemName: "photo.on.rectangle")
                        .foregroundColor(.secondary)
                    Text("Add \(placeholder) Photos")
                        .foregroundColor(.secondary)
                }
            } else {
                // Explicit height ensures the row inside a `Form` gets the correct intrinsic
                // size so the thumbnails are actually visible. Without this the content
                // height could collapse to zero, making the gallery appear empty.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(images.enumerated()), id: \.offset) { _, image in
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 80, height: 80)
                                .clipped()
                                .cornerRadius(8)
                        }
                    }
                    .padding(.vertical, 4) // a little breathing room top/bottom
                }
                .frame(height: 88) // 80 thumbnail + vertical padding
            }

            PhotosPicker(
                selection: $selectedItems,
                matching: .images
            ) {
                Label("Select Photos", systemImage: "plus")
            }
            .onChange(of: selectedItems) { newItems in
                Task {
                    for item in newItems {
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let uiImg = UIImage(data: data) {
                            await MainActor.run { images.append(uiImg) }
                        }
                    }

                    // Allow re-selecting the same images later by clearing selection.
                    await MainActor.run { selectedItems.removeAll() }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    MultiPhotoPickerView(images: .constant([]), placeholder: "Before")
}
#endif 
