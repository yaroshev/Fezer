import SwiftUI

struct ZoomableRemoteImage: View {
    let url: URL?
    @State private var image: UIImage?
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var doubleTapZoomed: Bool = false
    
    var body: some View {
        GeometryReader { geo in
            ScrollView([.horizontal, .vertical]) {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: geo.size.width)
                        .scaleEffect(scale)
                        .gesture(MagnificationGesture().onChanged { value in
                            scale = lastScale * value
                        }.onEnded { _ in
                            lastScale = max(1.0, min(scale, 4.0))
                            scale = lastScale
                        })
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                doubleTapZoomed.toggle()
                                scale = doubleTapZoomed ? 2.0 : 1.0
                                lastScale = scale
                            }
                        }
                } else {
                    ProgressView()
                        .task(id: url?.absoluteString) { await load() }
                        .onAppear { Task { await load() } }
                }
            }
        }
    }
    
    private func load() async {
        guard let url = url else { return }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            if let img = UIImage(data: data) { image = img }
        } catch {
            debugLog("ZoomableRemoteImage: failed to load: \(error)")
        }
    }
}


