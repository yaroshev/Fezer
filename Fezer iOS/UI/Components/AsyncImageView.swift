import SwiftUI

struct AsyncImageView: View {
    let url: String?
    let size: CGFloat
    let cornerRadius: CGFloat
    
    init(url: String?, size: CGFloat = 80, cornerRadius: CGFloat = 40) {
        self.url = url
        self.size = size
        self.cornerRadius = cornerRadius
    }
    
    var body: some View {
        Group {
            if let url = url, let imageURL = URL(string: url) {
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: size, height: size)
                        .overlay(
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                        )
                }
            } else {
                // Default avatar when no image is available
                Circle()
                    .fill(Color.blue.opacity(0.1))
                    .frame(width: size, height: size)
                    .overlay(
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: size * 0.6))
                            .foregroundColor(.blue)
                    )
            }
        }
    }
}

struct AsyncImageView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            AsyncImageView(url: nil, size: 80)
            AsyncImageView(url: "https://example.com/avatar.jpg", size: 120)
        }
        .padding()
    }
} 